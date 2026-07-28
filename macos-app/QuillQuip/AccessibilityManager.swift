//
//  AccessibilityManager.swift
//  QuillQuip
//
//  Manages accessibility permissions and system-wide text selection monitoring

import Foundation
import AppKit
import ApplicationServices
import Combine

// AX Observer callback function (must be at top level)
private func axObserverCallback(
    observer: AXObserver,
    element: AXUIElement,
    notification: CFString,
    refcon: UnsafeMutableRawPointer?
) -> Void {
    guard let refcon = refcon else { return }
    
    let manager = Unmanaged<AccessibilityManager>.fromOpaque(refcon).takeUnretainedValue()
    
    DispatchQueue.main.async {
        manager.handleAccessibilityNotification(observer, element, notification)
    }
}

class AccessibilityManager: ObservableObject {
    @Published var hasPermissions = false
    @Published var isMonitoring = false
    @Published var lastSelectedText = ""
    @Published var selectionCoordinates: CGPoint = .zero
    
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var workspaceMonitor: Any?
    private var axObserver: AXObserver?
    private var currentApplication: AXUIElement?
    private var debounceTimer: Timer?
    private var lastSelectionTime: Date = Date()
    
    // Performance monitoring
    private var eventCount = 0
    private var lastEventTime = Date()
    
    init() {
        checkPermissions()
        setupApplicationMonitoring()
    }
    
    deinit {
        stopMonitoring()
        cleanupObservers()
    }
    
    func checkPermissions() {
        hasPermissions = AXIsProcessTrusted()
        
        // If permissions changed and we were monitoring, restart monitoring
        if hasPermissions && isMonitoring {
            startMonitoring()
        } else if !hasPermissions {
            stopMonitoring()
        }
    }
    
    func requestPermissions() {
        let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        hasPermissions = trusted
        
        if trusted {
            print("✅ Accessibility permissions granted")
        } else {
            print("⚠️ Accessibility permissions required - please enable in System Preferences")
            openAccessibilityPreferences()
        }
    }
    
    func startMonitoring() {
        guard hasPermissions else {
            print("❌ Cannot start monitoring without accessibility permissions")
            requestPermissions()
            return
        }
        
        guard !isMonitoring else {
            print("⚠️ Already monitoring")
            return
        }
        
        isMonitoring = true
        
        // Start comprehensive monitoring
        setupGlobalEventMonitor()
        setupAccessibilityObserver()
        setupWorkspaceMonitoring()
        
        print("✅ Started QuillQuip text selection monitoring with AXObserver")
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        
        isMonitoring = false
        
        // Stop all monitoring
        cleanupObservers()
        
        // Cancel any pending debounce timer
        debounceTimer?.invalidate()
        debounceTimer = nil
        
        print("⏹️ Stopped QuillQuip text selection monitoring")
    }
    
    private func cleanupObservers() {
        // Remove global and local event monitors
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
        
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
        
        if let monitor = workspaceMonitor {
            NSWorkspace.shared.notificationCenter.removeObserver(monitor)
            workspaceMonitor = nil
        }
        
        // Clean up AX observer
        if let observer = axObserver {
            if let app = currentApplication {
                AXObserverRemoveNotification(observer, app, kAXSelectedTextChangedNotification as CFString)
                AXObserverRemoveNotification(observer, app, kAXValueChangedNotification as CFString)
            }
            
            // Stop the observer's run loop
            CFRunLoopRemoveSource(
                CFRunLoopGetCurrent(),
                AXObserverGetRunLoopSource(observer),
                .defaultMode
            )
            
            axObserver = nil
        }
        
        currentApplication = nil
    }
    
    private func setupApplicationMonitoring() {
        // Monitor application switches
        workspaceMonitor = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleApplicationSwitch(notification)
        }
    }
    
    private func setupGlobalEventMonitor() {
        // Monitor mouse events for text selection
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .leftMouseDragged, .rightMouseUp]) { [weak self] event in
            self?.handleMouseEvent(event)
        }
        
        // Monitor keyboard events for text selection
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyUp, .flagsChanged]) { [weak self] event in
            self?.handleKeyboardEvent(event)
            return event
        }
    }
    
    private func setupAccessibilityObserver() {
        guard hasPermissions else { return }
        
        // Get the currently focused application
        setupObserverForCurrentApplication()
    }
    
    private func setupWorkspaceMonitoring() {
        // Additional workspace monitoring for app focus changes
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.debouncedTextSelectionCheck()
        }
    }
    
    private func setupObserverForCurrentApplication() {
        // Clean up existing observer
        if let observer = axObserver {
            cleanupObservers()
        }
        
        let systemElement = AXUIElementCreateSystemWide()
        var focusedAppRef: AnyObject?
        
        let result = AXUIElementCopyAttributeValue(
            systemElement,
            kAXFocusedApplicationAttribute as CFString,
            &focusedAppRef
        )
        
        guard result == .success, let app = focusedAppRef else {
            print("⚠️ Could not get focused application for AX observer")
            return
        }
        
        currentApplication = app as! AXUIElement
        
        // Create AX observer
        var observer: AXObserver?
        let observerResult = AXObserverCreate(
            getApplicationPid(from: app as! AXUIElement),
            axObserverCallback,
            &observer
        )
        
        guard observerResult == .success, let axObserver = observer else {
            print("❌ Failed to create AX observer: \(observerResult.rawValue)")
            return
        }
        
        self.axObserver = axObserver
        
        // Add notifications for text changes
        let notifications: [CFString] = [
            kAXSelectedTextChangedNotification as CFString,
            kAXValueChangedNotification as CFString,
            kAXFocusedUIElementChangedNotification as CFString
        ]
        
        for notification in notifications {
            let addResult = AXObserverAddNotification(
                axObserver,
                app as! AXUIElement,
                notification,
                Unmanaged.passUnretained(self).toOpaque()
            )
            
            if addResult != .success {
                print("⚠️ Failed to add AX notification \(notification): \(addResult.rawValue)")
            }
        }
        
        // Add observer to run loop
        CFRunLoopAddSource(
            CFRunLoopGetCurrent(),
            AXObserverGetRunLoopSource(axObserver),
            .defaultMode
        )
        
        print("✅ Set up AX observer for current application")
    }
    
    private func getApplicationPid(from element: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        return pid
    }
    
    private func handleApplicationSwitch(_ notification: Notification) {
        // Re-setup observer for new application
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.setupObserverForCurrentApplication()
        }
    }
    
    private func handleMouseEvent(_ event: NSEvent) {
        eventCount += 1
        lastEventTime = Date()
        
        // Debounce mouse events to avoid excessive processing
        debouncedTextSelectionCheck()
    }
    
    private func handleKeyboardEvent(_ event: NSEvent) -> NSEvent? {
        eventCount += 1
        lastEventTime = Date()
        
        // Check for text selection keyboard shortcuts
        if event.type == .keyUp && event.modifierFlags.contains(.command) {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "a", "c", "x": // Select All, Copy, Cut
                debouncedTextSelectionCheck()
            default:
                break
            }
        }
        
        // Check for arrow keys with shift (text selection)
        if event.type == .keyUp && event.modifierFlags.contains(.shift) {
            let keyCode = event.keyCode
            // Arrow keys: left(123), right(124), up(126), down(125)
            if [123, 124, 125, 126].contains(keyCode) {
                debouncedTextSelectionCheck()
            }
        }
        
        return event
    }
    
    // MARK: - AX Observer Handling
    
    func handleAccessibilityNotification(_ observer: AXObserver, _ element: AXUIElement, _ notification: CFString) {
        let notificationString = notification as String
        
        switch notificationString {
        case kAXSelectedTextChangedNotification as String,
             kAXValueChangedNotification as String:
            debouncedTextSelectionCheck()
            
        case kAXFocusedUIElementChangedNotification as String:
            // Element focus changed, might need to update coordinates
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self.debouncedTextSelectionCheck()
            }
            
        default:
            break
        }
    }
    
    private func debouncedTextSelectionCheck() {
        // Cancel previous timer
        debounceTimer?.invalidate()
        
        // Start new timer
        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false) { [weak self] _ in
            self?.checkForSelectedText()
        }
    }
    
    private func handlePossibleTextSelection() {
        debouncedTextSelectionCheck()
    }
    
    private func checkForSelectedText() {
        guard hasPermissions else { return }
        
        let now = Date()
        
        // Avoid excessive processing
        guard now.timeIntervalSince(lastSelectionTime) > 0.1 else { return }
        lastSelectionTime = now
        
        if let (selectedText, coordinates, element) = getSelectedTextFromFocusedElementWithCoordinatesAndElement() {
            let trimmedText = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
            
            if !trimmedText.isEmpty && trimmedText.count > 2 && trimmedText != lastSelectedText {
                lastSelectedText = trimmedText
                selectionCoordinates = coordinates
                
                var pid: pid_t = 0
                AXUIElementGetPid(element, &pid)
                let app = NSRunningApplication(processIdentifier: pid)
                SelectionContext.shared.update(
                    element: element,
                    application: app,
                    selectedText: trimmedText,
                    coordinates: coordinates
                )
                
                NotificationCenter.default.post(
                    name: .textSelected,
                    object: nil,
                    userInfo: [
                        "text": trimmedText,
                        "coordinates": NSValue(point: coordinates),
                        "timestamp": now
                    ]
                )
                
                print("📝 Text selected: \"\(trimmedText.prefix(50))...\" at \(coordinates)")
            }
        }
    }
    
    private func getSelectedTextWithCoordinates() -> (String, CGPoint)? {
        if let (text, coordinates, _) = getSelectedTextFromFocusedElementWithCoordinatesAndElement() {
            return (text, coordinates)
        }
        
        // Clipboard fallback intentionally omitted here to avoid false-positive tooltips
        // after unrelated copy operations.
        return nil
    }
    
    private func getSelectedText() -> String? {
        return getSelectedTextWithCoordinates()?.0
    }
    
    private func getSelectedTextFromFocusedElementWithCoordinates() -> (String, CGPoint)? {
        if let (text, coordinates, _) = getSelectedTextFromFocusedElementWithCoordinatesAndElement() {
            return (text, coordinates)
        }
        return nil
    }
    
    private func getSelectedTextFromFocusedElementWithCoordinatesAndElement() -> (String, CGPoint, AXUIElement)? {
        let systemWideElement = AXUIElementCreateSystemWide()
        var focusedElementRef: AnyObject?
        
        let result = AXUIElementCopyAttributeValue(
            systemWideElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElementRef
        )
        
        guard result == .success, let focusedElementRef else {
            return nil
        }
        let element = focusedElementRef as! AXUIElement
        
        // Try to get selected text
        var selectedText: AnyObject?
        let textResult = AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextAttribute as CFString,
            &selectedText
        )
        
        var text: String?
        if textResult == .success, let selectedTextString = selectedText as? String, !selectedTextString.isEmpty {
            text = selectedTextString
        } else {
            // Fallback: try to get all text and selection range
            text = getTextFromSelectionRange(element: element)
        }
        
        guard let finalText = text, !finalText.isEmpty else {
            return nil
        }
        
        // Get coordinates of the element
        let coordinates = getElementCoordinates(element: element)
        
        return (finalText, coordinates, element)
    }
    
    private func getSelectedTextFromFocusedElement() -> String? {
        return getSelectedTextFromFocusedElementWithCoordinates()?.0
    }
    
    private func getElementCoordinates(element: AXUIElement) -> CGPoint {
        // Try to get position of the element
        var position: AnyObject?
        let positionResult = AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position)
        
        if positionResult == .success, let positionValue = position {
            var point = CGPoint.zero
            let success = AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
            if success {
                // Convert from window coordinates to screen coordinates
                return convertToScreenCoordinates(point)
            }
        }
        
        // Try to get size and calculate center
        var size: AnyObject?
        let sizeResult = AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size)
        
        if positionResult == .success && sizeResult == .success,
           let positionValue = position,
           let sizeValue = size {
            
            var point = CGPoint.zero
            var elementSize = CGSize.zero
            
            let positionSuccess = AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
            let sizeSuccess = AXValueGetValue(sizeValue as! AXValue, .cgSize, &elementSize)
            
            if positionSuccess && sizeSuccess {
                // Calculate center point
                let centerPoint = CGPoint(
                    x: point.x + elementSize.width / 2,
                    y: point.y + elementSize.height / 2
                )
                return convertToScreenCoordinates(centerPoint)
            }
        }
        
        // Fallback to current mouse location
        return NSEvent.mouseLocation
    }
    
    private func convertToScreenCoordinates(_ point: CGPoint) -> CGPoint {
        // macOS screen coordinates have origin at bottom-left
        // Convert to top-left origin system if needed
        guard let screen = NSScreen.main else { return point }
        
        let screenHeight = screen.frame.height
        return CGPoint(x: point.x, y: screenHeight - point.y)
    }
    
    private func getTextFromSelectionRange(element: AXUIElement) -> String? {
        var value: AnyObject?
        var selectedRange: AnyObject?
        
        // Get the text value
        let valueResult = AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)
        guard valueResult == .success, let textValue = value as? String else {
            return nil
        }
        
        // Get the selected text range
        let rangeResult = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &selectedRange)
        guard rangeResult == .success, let range = selectedRange else {
            return nil
        }
        
        // Extract range values
        var rangeValue: CFRange = CFRange()
        let success = AXValueGetValue(range as! AXValue, .cfRange, &rangeValue)
        
        if success && rangeValue.length > 0 && rangeValue.location >= 0 {
            let startIndex = textValue.index(textValue.startIndex, offsetBy: rangeValue.location)
            let endIndex = textValue.index(startIndex, offsetBy: rangeValue.length)
            
            if endIndex <= textValue.endIndex {
                return String(textValue[startIndex..<endIndex])
            }
        }
        
        return nil
    }
    
    private func getSelectedTextFromClipboard() -> String? {
        // This is a fallback method - only use if the text was just copied
        let pasteboard = NSPasteboard.general
        return pasteboard.string(forType: .string)
    }
    
    private func openAccessibilityPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
    
    // MARK: - Utility Methods
    
    func getSystemInfo() -> [String: Any] {
        return [
            "hasAccessibilityPermissions": hasPermissions,
            "isMonitoring": isMonitoring,
            "processName": ProcessInfo.processInfo.processName,
            "bundleIdentifier": Bundle.main.bundleIdentifier ?? "unknown",
            "lastSelectedText": lastSelectedText.isEmpty ? "None" : String(lastSelectedText.prefix(50)),
            "selectionCoordinates": selectionCoordinates,
            "eventCount": eventCount,
            "lastEventTime": lastEventTime
        ]
    }
    
    func getPerformanceStats() -> [String: Any] {
        return [
            "eventCount": eventCount,
            "lastEventTime": lastEventTime,
            "isMonitoring": isMonitoring,
            "hasAXObserver": axObserver != nil,
            "hasCurrentApplication": currentApplication != nil
        ]
    }
    
    func testAccessibility() -> Bool {
        guard hasPermissions else {
            print("❌ No accessibility permissions")
            return false
        }
        
        let systemWideElement = AXUIElementCreateSystemWide()
        var focusedAppRef: AnyObject?
        
        let result = AXUIElementCopyAttributeValue(
            systemWideElement,
            kAXFocusedApplicationAttribute as CFString,
            &focusedAppRef
        )
        
        if result == .success {
            print("✅ Accessibility API working - can access focused application")
            return true
        } else {
            print("❌ Accessibility API not working: \(result.rawValue)")
            return false
        }
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let textSelected = Notification.Name("QuillQuipTextSelected")
    static let accessibilityPermissionsChanged = Notification.Name("QuillQuipAccessibilityPermissionsChanged")
}
