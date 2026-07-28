//
//  TextReplacementEngine.swift
//  QuillQuip
//
//  Phase 5: Robust text replacement engine for system-wide text editing
//

import Foundation
import AppKit
import ApplicationServices
import Combine

// MARK: - Replacement Strategy Protocol

protocol ReplacementStrategy {
    var name: String { get }
    var priority: Int { get }
    func canReplace(element: AXUIElement, application: NSRunningApplication) -> Bool
    func replace(text: String, in element: AXUIElement, originalText: String) async throws -> ReplacementResult
}

// MARK: - Supporting Types

struct ReplacementResult {
    let success: Bool
    let strategy: String
    let originalText: String
    let newText: String
    let elementInfo: ElementInfo?
    let error: String?
    let timestamp: Date
    
    init(success: Bool, strategy: String, originalText: String, newText: String, elementInfo: ElementInfo? = nil, error: String? = nil) {
        self.success = success
        self.strategy = strategy
        self.originalText = originalText
        self.newText = newText
        self.elementInfo = elementInfo
        self.error = error
        self.timestamp = Date()
    }
}

struct ElementInfo {
    let role: String?
    let description: String?
    let value: String?
    let selectedRange: CFRange?
    let isEditable: Bool
    let isSecure: Bool
    let applicationName: String
    let bundleIdentifier: String?
    
    init(element: AXUIElement, application: NSRunningApplication) {
        self.applicationName = application.localizedName ?? "Unknown"
        self.bundleIdentifier = application.bundleIdentifier
        
        // Get role
        var roleRef: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        self.role = roleRef as? String
        
        // Get description
        var descRef: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXDescriptionAttribute as CFString, &descRef)
        self.description = descRef as? String
        
        // Get current value
        var valueRef: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef)
        self.value = valueRef as? String
        
        // Get selected range
        var rangeRef: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef)
        if let range = rangeRef {
            var cfRange = CFRange()
            if AXValueGetValue(range as! AXValue, .cfRange, &cfRange) {
                self.selectedRange = cfRange
            } else {
                self.selectedRange = nil
            }
        } else {
            self.selectedRange = nil
        }
        
        // Determine if editable via role heuristics (AXEditableAttribute is not a public constant)
        let editableRoles: Set<String> = [
            kAXTextFieldRole as String,
            kAXTextAreaRole as String,
            kAXComboBoxRole as String
        ]
        self.isEditable = role.map { editableRoles.contains($0) } ?? false
        
        // Check if secure field (password)
        var subroleRef: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleRef)
        let subrole = subroleRef as? String
        self.isSecure = subrole == (kAXSecureTextFieldSubrole as String) || role == (kAXSecureTextFieldSubrole as String)
    }
}

struct UndoAction {
    let id: UUID
    let originalText: String
    let newText: String
    let element: AXUIElement
    let elementInfo: ElementInfo
    let timestamp: Date
    let strategy: String
    
    init(originalText: String, newText: String, element: AXUIElement, elementInfo: ElementInfo, strategy: String) {
        self.id = UUID()
        self.originalText = originalText
        self.newText = newText
        self.element = element
        self.elementInfo = elementInfo
        self.timestamp = Date()
        self.strategy = strategy
    }
}

enum ReplacementError: Error, LocalizedError {
    case noFocusedElement
    case elementNotEditable
    case secureField
    case accessibilityPermissionDenied
    case strategyFailed(String)
    case allStrategiesFailed
    case textTooLong(Int)
    case invalidRange
    case applicationNotSupported(String)
    
    var errorDescription: String? {
        switch self {
        case .noFocusedElement:
            return "No focused text element found"
        case .elementNotEditable:
            return "Text element is not editable"
        case .secureField:
            return "Cannot replace text in password fields"
        case .accessibilityPermissionDenied:
            return "Accessibility permissions are required"
        case .strategyFailed(let strategy):
            return "Text replacement failed using \(strategy)"
        case .allStrategiesFailed:
            return "All text replacement strategies failed"
        case .textTooLong(let length):
            return "Text is too long (\(length) characters)"
        case .invalidRange:
            return "Invalid text selection range"
        case .applicationNotSupported(let app):
            return "Text replacement not supported in \(app)"
        }
    }
}

// MARK: - Text Replacement Engine

class TextReplacementEngine: ObservableObject {
    
    // MARK: - Properties
    
    @Published var isReplacing = false
    @Published var lastResult: ReplacementResult?
    @Published var undoHistory: [UndoAction] = []
    
    private var strategies: [ReplacementStrategy] = []
    private let maxUndoHistory = 50
    private let maxTextLength = 10000
    
    // Configuration
    private let retryAttempts = 2
    private let retryDelay: TimeInterval = 0.5
    
    // MARK: - Initialization
    
    init() {
        setupReplacementStrategies()
    }
    
    private func setupReplacementStrategies() {
        // Order by priority (highest first)
        strategies = [
            AccessibilityReplacementStrategy(),
            PasteboardSimulationStrategy(),
            KeyboardSimulationStrategy(),
            ClipboardFallbackStrategy()
        ]
        
        // Sort by priority
        strategies.sort { $0.priority > $1.priority }
    }
    
    // MARK: - Public Methods
    
    /// Replace selected text with new text using the best available strategy
    func replaceSelectedText(with newText: String) async -> ReplacementResult {
        guard !isReplacing else {
            return ReplacementResult(
                success: false,
                strategy: "none",
                originalText: "",
                newText: newText,
                error: "Replacement already in progress"
            )
        }
        
        await MainActor.run {
            isReplacing = true
        }
        
        defer {
            Task { @MainActor in
                isReplacing = false
            }
        }
        
        do {
            // Validate input
            guard newText.count <= maxTextLength else {
                throw ReplacementError.textTooLong(newText.count)
            }
            
            // Prefer the element captured at selection time so we don't
            // accidentally target QuillQuip / the wrong field.
            let focused: (AXUIElement, NSRunningApplication)?
            if SelectionContext.shared.isFresh,
               let element = SelectionContext.shared.element,
               let application = SelectionContext.shared.application {
                focused = (element, application)
            } else {
                focused = await getFocusedElementAndApplication()
            }
            
            guard let (element, application) = focused else {
                throw ReplacementError.noFocusedElement
            }
            
            // Re-activate source app so paste/selection APIs work
            if application.processIdentifier != NSRunningApplication.current.processIdentifier {
                application.activate(options: [.activateIgnoringOtherApps])
                try await Task.sleep(nanoseconds: 80_000_000)
            }
            
            // Create element info
            let elementInfo = ElementInfo(element: element, application: application)
            
            // Check if element is editable
            guard elementInfo.isEditable else {
                throw ReplacementError.elementNotEditable
            }
            
            // Don't allow replacement in secure fields
            guard !elementInfo.isSecure else {
                throw ReplacementError.secureField
            }
            
            // Get original selected text
            let originalText = getSelectedText(from: element) ?? ""
            
            // Try each strategy in order of priority
            var lastError: Error?
            
            for strategy in strategies {
                if strategy.canReplace(element: element, application: application) {
                    do {
                        let result = try await strategy.replace(
                            text: newText,
                            in: element,
                            originalText: originalText
                        )
                        
                        if result.success {
                            // Store undo action
                            let undoAction = UndoAction(
                                originalText: originalText,
                                newText: newText,
                                element: element,
                                elementInfo: elementInfo,
                                strategy: strategy.name
                            )
                            
                            await MainActor.run {
                                addUndoAction(undoAction)
                                lastResult = result
                            }
                            
                            print("✅ Text replacement successful using \(strategy.name)")
                            return result
                        }
                        
                    } catch {
                        lastError = error
                        print("⚠️ Strategy \(strategy.name) failed: \(error.localizedDescription)")
                        continue
                    }
                }
            }
            
            // All strategies failed
            throw lastError ?? ReplacementError.allStrategiesFailed
            
        } catch {
            let result = ReplacementResult(
                success: false,
                strategy: "none",
                originalText: "",
                newText: newText,
                error: error.localizedDescription
            )
            
            await MainActor.run {
                lastResult = result
            }
            
            print("❌ Text replacement failed: \(error.localizedDescription)")
            return result
        }
    }
    
    /// Undo the last text replacement
    func undoLastReplacement() async -> Bool {
        guard let lastUndo = undoHistory.first else {
            print("⚠️ No undo actions available")
            return false
        }
        
        // Try to restore the original text
        do {
            let result = try await restoreText(undoAction: lastUndo)
            
            if result.success {
                await MainActor.run {
                    // Remove the undo action
                    undoHistory.removeFirst()
                    lastResult = result
                }
                
                print("✅ Undo successful")
                return true
            } else {
                print("❌ Undo failed: \(result.error ?? "Unknown error")")
                return false
            }
            
        } catch {
            print("❌ Undo failed: \(error.localizedDescription)")
            return false
        }
    }
    
    /// Check if the current focused element can have its text replaced
    func canReplaceCurrentSelection() async -> Bool {
        guard let (element, application) = await getFocusedElementAndApplication() else {
            return false
        }
        
        let elementInfo = ElementInfo(element: element, application: application)
        
        // Basic checks
        guard elementInfo.isEditable && !elementInfo.isSecure else {
            return false
        }
        
        // Check if any strategy can handle this element
        return strategies.contains { strategy in
            strategy.canReplace(element: element, application: application)
        }
    }
    
    /// Get information about the current focused element
    func getCurrentElementInfo() async -> ElementInfo? {
        guard let (element, application) = await getFocusedElementAndApplication() else {
            return nil
        }
        
        return ElementInfo(element: element, application: application)
    }
    
    // MARK: - Private Methods
    
    private func getFocusedElementAndApplication() async -> (AXUIElement, NSRunningApplication)? {
        let systemElement = AXUIElementCreateSystemWide()
        
        // Get focused application
        var focusedAppRef: AnyObject?
        guard AXUIElementCopyAttributeValue(systemElement, kAXFocusedApplicationAttribute as CFString, &focusedAppRef) == .success,
              let focusedApp = focusedAppRef else {
            return nil
        }
        
        // Get PID of focused application
        var pid: pid_t = 0
        guard AXUIElementGetPid(focusedApp as! AXUIElement, &pid) == .success else {
            return nil
        }
        
        // Get NSRunningApplication
        guard let runningApp = NSRunningApplication(processIdentifier: pid) else {
            return nil
        }
        
        // Get focused UI element
        var focusedElementRef: AnyObject?
        guard AXUIElementCopyAttributeValue(systemElement, kAXFocusedUIElementAttribute as CFString, &focusedElementRef) == .success,
              let focusedElement = focusedElementRef else {
            return nil
        }
        
        return (focusedElement as! AXUIElement, runningApp)
    }
    
    private func getSelectedText(from element: AXUIElement) -> String? {
        // Try to get selected text directly
        var selectedTextRef: AnyObject?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selectedTextRef) == .success,
           let selectedText = selectedTextRef as? String,
           !selectedText.isEmpty {
            return selectedText
        }
        
        // Fallback: get text value and selection range
        var valueRef: AnyObject?
        var rangeRef: AnyObject?
        
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
              let textValue = valueRef as? String,
              AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let range = rangeRef else {
            return nil
        }
        
        var cfRange = CFRange()
        guard AXValueGetValue(range as! AXValue, .cfRange, &cfRange) else {
            return nil
        }
        
        guard cfRange.location >= 0,
              cfRange.length > 0,
              cfRange.location + cfRange.length <= textValue.count else {
            return nil
        }
        
        let startIndex = textValue.index(textValue.startIndex, offsetBy: cfRange.location)
        let endIndex = textValue.index(startIndex, offsetBy: cfRange.length)
        
        return String(textValue[startIndex..<endIndex])
    }
    
    private func restoreText(undoAction: UndoAction) async throws -> ReplacementResult {
        // Find the strategy that was used originally
        guard let strategy = strategies.first(where: { $0.name == undoAction.strategy }) else {
            throw ReplacementError.strategyFailed(undoAction.strategy)
        }
        
        // Try to restore using the same strategy
        return try await strategy.replace(
            text: undoAction.originalText,
            in: undoAction.element,
            originalText: undoAction.newText
        )
    }
    
    private func addUndoAction(_ action: UndoAction) {
        undoHistory.insert(action, at: 0)
        
        // Limit history size
        if undoHistory.count > maxUndoHistory {
            undoHistory = Array(undoHistory.prefix(maxUndoHistory))
        }
    }
    
    // MARK: - Public Utility Methods
    
    func clearUndoHistory() {
        undoHistory.removeAll()
    }
    
    func getReplacementStats() -> [String: Any] {
        return [
            "totalStrategies": strategies.count,
            "strategiesAvailable": strategies.map { $0.name },
            "undoHistoryCount": undoHistory.count,
            "lastResult": lastResult?.success ?? false,
            "isReplacing": isReplacing
        ]
    }
}

// MARK: - Replacement Strategies

// Strategy 1: Selection-scoped Accessibility API replacement
class AccessibilityReplacementStrategy: ReplacementStrategy {
    let name = "Accessibility API"
    let priority = 100
    
    func canReplace(element: AXUIElement, application: NSRunningApplication) -> Bool {
        var selectedSettable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &selectedSettable) == .success,
           selectedSettable.boolValue {
            return true
        }
        
        var valueSettable: DarwinBoolean = false
        let result = AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &valueSettable)
        return result == .success && valueSettable.boolValue
    }
    
    func replace(text: String, in element: AXUIElement, originalText: String) async throws -> ReplacementResult {
        // 1) Preferred: replace only the current selection
        var selectedSettable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &selectedSettable) == .success,
           selectedSettable.boolValue {
            let selectedResult = AXUIElementSetAttributeValue(
                element,
                kAXSelectedTextAttribute as CFString,
                text as CFString
            )
            if selectedResult == .success {
                return ReplacementResult(
                    success: true,
                    strategy: name,
                    originalText: originalText,
                    newText: text
                )
            }
        }
        
        // 2) Fallback: splice into full value using selected range
        var valueRef: AnyObject?
        var rangeRef: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
              let fullValue = valueRef as? String,
              AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeValue = rangeRef else {
            throw ReplacementError.strategyFailed("\(name): unable to read value/range")
        }
        
        var cfRange = CFRange()
        guard AXValueGetValue(rangeValue as! AXValue, .cfRange, &cfRange),
              cfRange.location >= 0,
              cfRange.length >= 0,
              cfRange.location + cfRange.length <= fullValue.utf16.count else {
            throw ReplacementError.invalidRange
        }
        
        let nsValue = fullValue as NSString
        let nsRange = NSRange(location: cfRange.location, length: cfRange.length)
        let replaced = nsValue.replacingCharacters(in: nsRange, with: text)
        
        let setResult = AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, replaced as CFString)
        if setResult == .success {
            // Best-effort caret restore after the inserted text
            var newRange = CFRange(location: cfRange.location + (text as NSString).length, length: 0)
            if let axRange = AXValueCreate(.cfRange, &newRange) {
                AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, axRange)
            }
            return ReplacementResult(
                success: true,
                strategy: name,
                originalText: originalText,
                newText: text
            )
        }
        
        throw ReplacementError.strategyFailed("\(name): AX error \(setResult.rawValue)")
    }
}

// Strategy 2: Pasteboard simulation (copy/paste into existing selection)
class PasteboardSimulationStrategy: ReplacementStrategy {
    let name = "Pasteboard Simulation"
    let priority = 80
    
    func canReplace(element: AXUIElement, application: NSRunningApplication) -> Bool {
        return true
    }
    
    func replace(text: String, in element: AXUIElement, originalText: String) async throws -> ReplacementResult {
        // Bring source app forward and focus the captured element
        if let app = SelectionContext.shared.application {
            app.activate(options: [.activateIgnoringOtherApps])
            try await Task.sleep(nanoseconds: 60_000_000)
        }
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        
        let pasteboard = NSPasteboard.general
        let originalClipboard = pasteboard.string(forType: .string)
        
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        try await Task.sleep(nanoseconds: 40_000_000)
        
        // Cmd+V — assumes selection is still active in the source field
        let pasteDown = CGEvent(keyboardEventSource: nil, virtualKey: 0x09, keyDown: true)
        pasteDown?.flags = .maskCommand
        pasteDown?.post(tap: .cghidEventTap)
        
        let pasteUp = CGEvent(keyboardEventSource: nil, virtualKey: 0x09, keyDown: false)
        pasteUp?.flags = .maskCommand
        pasteUp?.post(tap: .cghidEventTap)
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        if let original = originalClipboard {
            pasteboard.clearContents()
            pasteboard.setString(original, forType: .string)
        }
        
        return ReplacementResult(
            success: true,
            strategy: name,
            originalText: originalText,
            newText: text
        )
    }
}

// Strategy 3: Type replacement text over the current selection (no Cmd+A)
class KeyboardSimulationStrategy: ReplacementStrategy {
    let name = "Keyboard Simulation"
    let priority = 40
    
    func canReplace(element: AXUIElement, application: NSRunningApplication) -> Bool {
        return true
    }
    
    func replace(text: String, in element: AXUIElement, originalText: String) async throws -> ReplacementResult {
        if let app = SelectionContext.shared.application {
            app.activate(options: [.activateIgnoringOtherApps])
            try await Task.sleep(nanoseconds: 60_000_000)
        }
        
        // Delete current selection, then type the new text
        let deleteDown = CGEvent(keyboardEventSource: nil, virtualKey: 0x33, keyDown: true) // Delete
        deleteDown?.post(tap: .cghidEventTap)
        let deleteUp = CGEvent(keyboardEventSource: nil, virtualKey: 0x33, keyDown: false)
        deleteUp?.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: 30_000_000)
        
        for char in text {
            if let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true) {
                let utf16 = Array(String(char).utf16)
                utf16.withUnsafeBufferPointer { buffer in
                    if let baseAddress = buffer.baseAddress {
                        event.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: baseAddress)
                    }
                }
                event.post(tap: .cghidEventTap)
                
                if let upEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) {
                    upEvent.post(tap: .cghidEventTap)
                }
            }
        }
        
        return ReplacementResult(
            success: true,
            strategy: name,
            originalText: originalText,
            newText: text
        )
    }
}

// Strategy 4: Clipboard fallback (manual paste) — not an in-place success
class ClipboardFallbackStrategy: ReplacementStrategy {
    let name = "Clipboard Fallback"
    let priority = 1
    
    func canReplace(element: AXUIElement, application: NSRunningApplication) -> Bool {
        return true
    }
    
    func replace(text: String, in element: AXUIElement, originalText: String) async throws -> ReplacementResult {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        await MainActor.run {
            NotificationCenter.default.post(
                name: .textReplacementFallback,
                object: nil,
                userInfo: [
                    "text": text,
                    "message": "Text copied to clipboard. Press ⌘V to paste."
                ]
            )
        }
        
        // Not an in-place replacement — surface as failure with guidance
        return ReplacementResult(
            success: false,
            strategy: name,
            originalText: originalText,
            newText: text,
            error: "Copied to clipboard — press ⌘V to paste"
        )
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let textReplacementSuccess = Notification.Name("QuillQuipTextReplacementSuccess")
    static let textReplacementFailed = Notification.Name("QuillQuipTextReplacementFailed")
    static let textReplacementFallback = Notification.Name("QuillQuipTextReplacementFallback")
    static let undoActionAvailable = Notification.Name("QuillQuipUndoActionAvailable")
}
