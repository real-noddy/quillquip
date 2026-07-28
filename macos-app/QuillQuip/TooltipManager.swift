//
//  TooltipManager.swift
//  QuillQuip
//
//  Phase 4: Tooltip lifecycle management and coordination

import AppKit
import SwiftUI
import Combine

class TooltipManager: ObservableObject {
    
    // MARK: - Properties
    
    @Published var isTooltipVisible = false
    @Published var currentSelectedText = ""
    @Published var lastOperation: APIClient.TextOperation?
    
    private var currentTooltipWindow: TooltipWindow?
    private var currentViewController: TooltipViewController?
    private var apiClient: APIClient
    private var cancellables = Set<AnyCancellable>()
    
    // Configuration
    private let minimumTextLength = 3
    private let maximumTextLength = 5000
    private let showDelay: TimeInterval = 0.3
    private let hideDelay: TimeInterval = 0.1
    
    // Timers
    private var showTimer: Timer?
    private var hideTimer: Timer?
    
    // Text processing state
    private var lastSelectionTime = Date()
    private var lastSelectionCoordinates = CGPoint.zero
    
    // MARK: - Initialization
    
    init(apiClient: APIClient) {
        self.apiClient = apiClient
        setupNotificationObservers()
        setupKeyboardMonitoring()
    }
    
    deinit {
        hideTooltip(animated: false)
        cancellables.removeAll()
        showTimer?.invalidate()
        hideTimer?.invalidate()
    }
    
    // MARK: - Public Methods
    
    func showTooltip(for text: String, at coordinates: CGPoint) {
        // Validate text
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard validateText(trimmedText) else {
            return
        }
        
        // Update state
        currentSelectedText = trimmedText
        lastSelectionTime = Date()
        lastSelectionCoordinates = coordinates
        
        // Cancel any pending hide timer
        hideTimer?.invalidate()
        hideTimer = nil
        
        // If tooltip is already showing and it's the same text, don't recreate
        if isTooltipVisible,
           let currentVC = currentViewController,
           currentVC.selectedText == trimmedText {
            
            // Just reset the auto-hide timer
            currentVC.resetAutoHideTimer()
            return
        }
        
        // Hide existing tooltip if any
        if isTooltipVisible {
            hideTooltip(animated: false)
        }
        
        // Delay showing to avoid flicker during text selection
        showTimer?.invalidate()
        showTimer = Timer.scheduledTimer(withTimeInterval: showDelay, repeats: false) { [weak self] _ in
            self?.createAndShowTooltip(text: trimmedText, coordinates: coordinates)
        }
    }
    
    func hideTooltip(animated: Bool = true) {
        guard isTooltipVisible else { return }
        
        // Cancel show timer if pending
        showTimer?.invalidate()
        showTimer = nil
        
        if animated {
            hideTimer?.invalidate()
            hideTimer = Timer.scheduledTimer(withTimeInterval: hideDelay, repeats: false) { [weak self] _ in
                self?.performHideTooltip()
            }
        } else {
            performHideTooltip()
        }
    }
    
    func moveTooltip(to coordinates: CGPoint) {
        guard isTooltipVisible,
              let window = currentTooltipWindow else { return }
        
        // Update coordinates and reposition window
        lastSelectionCoordinates = coordinates
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            
            var frame = window.frame
            frame.origin = coordinates
            
            // Apply smart positioning
            window.positionTooltip(at: coordinates)
        }
    }
    
    func getCurrentTooltipInfo() -> [String: Any] {
        return [
            "isVisible": isTooltipVisible,
            "selectedText": currentSelectedText,
            "textLength": currentSelectedText.count,
            "coordinates": NSValue(point: lastSelectionCoordinates),
            "lastOperation": lastOperation?.rawValue ?? "none",
            "windowExists": currentTooltipWindow != nil,
            "viewControllerExists": currentViewController != nil
        ]
    }
    
    // MARK: - Private Methods
    
    private func setupNotificationObservers() {
        // Phase 6 uses QuillQuipWindowManager as the single tooltip owner.
        // Keep dismiss / state observers, but do not also show a second tooltip.
        
        // Listen for dismiss requests
        NotificationCenter.default.publisher(for: .dismissTooltip)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.hideTooltip()
            }
            .store(in: &cancellables)
        
        // Listen for text processed events
        NotificationCenter.default.publisher(for: .textProcessed)
            .compactMap { $0.userInfo?["operation"] as? String }
            .compactMap { APIClient.TextOperation(rawValue: $0) }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] operation in
                self?.lastOperation = operation
            }
            .store(in: &cancellables)
        
        // Listen for application deactivation
        NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.hideTooltip()
            }
            .store(in: &cancellables)
        
        // Listen for accessibility permission changes
        NotificationCenter.default.publisher(for: .accessibilityPermissionsChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                // Hide tooltip if permissions lost
                self?.hideTooltip()
            }
            .store(in: &cancellables)
    }
    
    private func setupKeyboardMonitoring() {
        // Monitor keyboard events that should hide tooltip
        NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            self?.handleKeyboardEvent(event)
        }
        
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            self?.handleKeyboardEvent(event)
            return event
        }
    }
    
    private func handleTextSelection(text: String, coordinates: CGPoint) {
        print("📝 TooltipManager received text selection: \"\(text.prefix(50))...\" at \(coordinates)")
        
        // Check if API client is connected
        guard apiClient.isConnected else {
            print("⚠️ API client not connected, skipping tooltip")
            return
        }
        
        showTooltip(for: text, at: coordinates)
    }
    
    private func handleKeyboardEvent(_ event: NSEvent) {
        // Hide tooltip on certain key presses
        switch event.keyCode {
        case 53: // Escape
            hideTooltip()
        case 36: // Return/Enter
            // Don't hide on return - might be submitting text
            break
        case 51, 117: // Delete/Forward Delete
            hideTooltip()
        default:
            // Hide on most other keys to avoid interference
            if event.modifierFlags.contains(.command) {
                hideTooltip()
            }
        }
    }
    
    private func validateText(_ text: String) -> Bool {
        // Check length constraints
        guard text.count >= minimumTextLength,
              text.count <= maximumTextLength else {
            return false
        }
        
        // Check for valid content (not just whitespace or special characters)
        let alphanumericCharacters = CharacterSet.alphanumerics
        let textCharacterSet = CharacterSet(charactersIn: text)
        let hasValidContent = !alphanumericCharacters.isDisjoint(with: textCharacterSet)
        
        return hasValidContent
    }
    
    private func createAndShowTooltip(text: String, coordinates: CGPoint) {
        // Create view controller
        let viewController = TooltipViewController(
            selectedText: text,
            coordinates: coordinates,
            apiClient: apiClient
        )
        
        // Create window
        let window = TooltipWindow(
            viewController: viewController,
            at: coordinates
        )
        
        // Store references
        currentViewController = viewController
        currentTooltipWindow = window
        
        // Update state
        isTooltipVisible = true
        
        print("✅ Tooltip shown for text: \"\(text.prefix(30))...\"")
        
        // Post notification
        NotificationCenter.default.post(
            name: .tooltipDidShow,
            object: nil,
            userInfo: [
                "text": text,
                "coordinates": NSValue(point: coordinates)
            ]
        )
    }
    
    private func performHideTooltip() {
        guard isTooltipVisible else { return }
        
        // Animate out if view controller supports it
        if let viewController = currentViewController {
            viewController.animateOut { [weak self] in
                self?.completeHideTooltip()
            }
        } else {
            completeHideTooltip()
        }
    }
    
    private func completeHideTooltip() {
        // Close window
        currentTooltipWindow?.close()
        
        // Clear references
        currentViewController = nil
        currentTooltipWindow = nil
        
        // Update state
        isTooltipVisible = false
        
        print("✅ Tooltip hidden")
        
        // Post notification
        NotificationCenter.default.post(
            name: .tooltipDidHide,
            object: nil
        )
    }
    
    // MARK: - Debug Methods
    
    func forceShowTooltip(text: String = "Sample text for testing QuillQuip tooltip functionality") {
        let centerPoint = CGPoint(
            x: NSScreen.main?.frame.midX ?? 400,
            y: NSScreen.main?.frame.midY ?? 300
        )
        
        showTooltip(for: text, at: centerPoint)
    }
    
    func getDebugInfo() -> [String: Any] {
        var info = getCurrentTooltipInfo()
        info["showDelay"] = showDelay
        info["hideDelay"] = hideDelay
        info["minimumTextLength"] = minimumTextLength
        info["maximumTextLength"] = maximumTextLength
        info["apiClientConnected"] = apiClient.isConnected
        info["lastSelectionTime"] = lastSelectionTime
        
        return info
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let tooltipDidShow = Notification.Name("QuillQuipTooltipDidShow")
    static let tooltipDidHide = Notification.Name("QuillQuipTooltipDidHide")
    static let tooltipStateChanged = Notification.Name("QuillQuipTooltipStateChanged")
}
