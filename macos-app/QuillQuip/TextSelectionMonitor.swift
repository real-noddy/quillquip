//
//  TextSelectionMonitor.swift
//  QuillQuip
//
//  Monitors text selection events and coordinates with AccessibilityManager

import Foundation
import AppKit
import Combine

class TextSelectionMonitor: ObservableObject {
    @Published var isMonitoring = false
    @Published var lastSelectedText = ""
    @Published var selectionCount = 0
    
    private var accessibilityManager: AccessibilityManager?
    private var cancellables = Set<AnyCancellable>()
    private var selectionTimer: Timer?
    
    init() {
        setupNotificationObservers()
    }
    
    deinit {
        stopMonitoring()
        cancellables.removeAll()
    }
    
    func setAccessibilityManager(_ manager: AccessibilityManager) {
        self.accessibilityManager = manager
    }
    
    func startMonitoring() {
        guard let accessibilityManager = accessibilityManager else {
            print("❌ Cannot start monitoring without AccessibilityManager")
            return
        }
        
        guard accessibilityManager.hasPermissions else {
            print("❌ Cannot start monitoring without accessibility permissions")
            accessibilityManager.requestPermissions()
            return
        }
        
        isMonitoring = true
        accessibilityManager.startMonitoring()
        
        // Start periodic checking for text selection
        startPeriodicSelectionCheck()
        
        print("✅ TextSelectionMonitor started")
    }
    
    func stopMonitoring() {
        isMonitoring = false
        accessibilityManager?.stopMonitoring()
        
        // Stop periodic checking
        selectionTimer?.invalidate()
        selectionTimer = nil
        
        print("⏹️ TextSelectionMonitor stopped")
    }
    
    private func setupNotificationObservers() {
        // Listen for text selection events
        NotificationCenter.default.publisher(for: .textSelected)
            .compactMap { $0.userInfo?["text"] as? String }
            .sink { [weak self] text in
                self?.handleTextSelection(text)
            }
            .store(in: &cancellables)
        
        // Listen for accessibility permission changes
        NotificationCenter.default.publisher(for: .accessibilityPermissionsChanged)
            .sink { [weak self] _ in
                self?.handlePermissionsChanged()
            }
            .store(in: &cancellables)
    }
    
    private func handleTextSelection(_ text: String) {
        guard isMonitoring else { return }
        
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Filter out very short selections or duplicates
        guard trimmedText.count > 2,
              trimmedText != lastSelectedText else {
            return
        }
        
        lastSelectedText = trimmedText
        selectionCount += 1
        
        print("📝 New text selection (\(selectionCount)): \"\(trimmedText.prefix(50))...\"")
        
        // Get coordinates from accessibility manager if available
        var coordinates = CGPoint.zero
        if let accessibilityManager = accessibilityManager {
            coordinates = accessibilityManager.selectionCoordinates
        }
        
        // Post notification for other components
        NotificationCenter.default.post(
            name: .textSelectionProcessed,
            object: nil,
            userInfo: [
                "text": trimmedText,
                "coordinates": NSValue(point: coordinates),
                "selectionCount": selectionCount,
                "timestamp": Date()
            ]
        )
    }
    
    private func handlePermissionsChanged() {
        if let accessibilityManager = accessibilityManager,
           accessibilityManager.hasPermissions && !isMonitoring {
            // Auto-start monitoring if permissions were just granted
            startMonitoring()
        }
    }
    
    private func startPeriodicSelectionCheck() {
        // Check for text selection every 2 seconds as a backup
        selectionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.performPeriodicCheck()
        }
    }
    
    private func performPeriodicCheck() {
        guard isMonitoring,
              let accessibilityManager = accessibilityManager,
              accessibilityManager.hasPermissions else {
            return
        }
        
        // This could be used for additional text selection detection methods
        // Currently, we rely on the event-based system in AccessibilityManager
    }
    
    // MARK: - Public Methods
    
    func clearSelection() {
        lastSelectedText = ""
        selectionCount = 0
    }
    
    func getSelectionStats() -> [String: Any] {
        return [
            "isMonitoring": isMonitoring,
            "selectionCount": selectionCount,
            "lastSelection": lastSelectedText.isEmpty ? "None" : String(lastSelectedText.prefix(50)),
            "hasAccessibility": accessibilityManager?.hasPermissions ?? false
        ]
    }
    
    func simulateTextSelection(_ text: String) {
        // For testing purposes
        handleTextSelection(text)
    }
}

// MARK: - Additional Notification Extensions

extension Notification.Name {
    static let textSelectionProcessed = Notification.Name("QuillQuipTextSelectionProcessed")
    static let monitoringStatusChanged = Notification.Name("QuillQuipMonitoringStatusChanged")
}
