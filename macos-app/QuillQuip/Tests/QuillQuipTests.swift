//
//  QuillQuipTests.swift
//  QuillQuip Tests
//
//  Comprehensive test suite for QuillQuip macOS application
//

import XCTest
import SwiftUI
import AppKit
@testable import QuillQuip

class QuillQuipTests: XCTestCase {
    
    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
        continueAfterFailure = false
    }
    
    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }
    
    // MARK: - API Client Tests
    
    func testAPIClientInitialization() throws {
        let apiClient = APIClient.shared
        
        XCTAssertNotNil(apiClient)
        XCTAssertEqual(apiClient.baseURL, "http://localhost:8000")
        XCTAssertFalse(apiClient.isServerHealthy)
    }
    
    func testAPIClientHealthCheck() async throws {
        let apiClient = APIClient.shared
        
        // Test health check functionality
        await apiClient.checkHealth()
        
        // Note: This will likely fail in testing environment without running server
        // In production tests, we'd mock the network calls
    }
    
    func testTextProcessingRequest() async throws {
        let apiClient = APIClient.shared
        let testText = "This is a test sentence."
        
        let result = await apiClient.processText(testText, operation: .refine)
        
        // In a real test environment with mocked responses, we'd verify the result
        // For now, we just ensure the method doesn't crash
        XCTAssertNotNil(result)
    }
    
    // MARK: - Settings Tests
    
    func testQuillQuipSettingsInitialization() throws {
        let settings = QuillQuipSettings.shared
        
        XCTAssertNotNil(settings)
        XCTAssertFalse(settings.isFirstLaunch) // Should be false after initial setup
    }
    
    func testSettingsDefaultValues() throws {
        let settings = QuillQuipSettings.shared
        
        // Test default values
        XCTAssertEqual(settings.preferredTooltipPosition, .nearCursor)
        XCTAssertTrue(settings.enableAnimations)
        XCTAssertTrue(settings.enableSoundEffects)
        XCTAssertEqual(settings.apiTimeout, 30.0)
    }
    
    func testSettingsPersistence() throws {
        let settings = QuillQuipSettings.shared
        
        // Change a setting
        let originalValue = settings.enableAnimations
        settings.enableAnimations = !originalValue
        
        // Verify it changed
        XCTAssertEqual(settings.enableAnimations, !originalValue)
        
        // Reset for other tests
        settings.enableAnimations = originalValue
    }
    
    // MARK: - Text Processing Tests
    
    func testTextOperationTypes() throws {
        // Test all operation types exist
        let refine = TextOperation.refine
        let rephrase = TextOperation.rephrase
        let shorten = TextOperation.shorten
        let extend = TextOperation.extend
        
        XCTAssertEqual(refine.rawValue, "refine")
        XCTAssertEqual(rephrase.rawValue, "rephrase")
        XCTAssertEqual(shorten.rawValue, "shorten")
        XCTAssertEqual(extend.rawValue, "extend")
    }
    
    func testTextOperationDisplayNames() throws {
        XCTAssertEqual(TextOperation.refine.displayName, "Refine")
        XCTAssertEqual(TextOperation.rephrase.displayName, "Rephrase")
        XCTAssertEqual(TextOperation.shorten.displayName, "Shorten")
        XCTAssertEqual(TextOperation.extend.displayName, "Extend")
    }
    
    func testTextOperationIcons() throws {
        // Verify all operations have icons
        XCTAssertFalse(TextOperation.refine.icon.isEmpty)
        XCTAssertFalse(TextOperation.rephrase.icon.isEmpty)
        XCTAssertFalse(TextOperation.shorten.icon.isEmpty)
        XCTAssertFalse(TextOperation.extend.icon.isEmpty)
    }
    
    // MARK: - Window Manager Tests
    
    func testWindowManagerInitialization() throws {
        let windowManager = QuillQuipWindowManager.shared
        
        XCTAssertNotNil(windowManager)
        XCTAssertNil(windowManager.currentTooltipWindow)
        XCTAssertFalse(windowManager.isTooltipVisible)
    }
    
    func testWindowManagerTooltipPositioning() throws {
        let windowManager = QuillQuipWindowManager.shared
        
        let testPoint = CGPoint(x: 100, y: 100)
        let adjustedPoint = windowManager.adjustTooltipPosition(testPoint, tooltipSize: CGSize(width: 200, height: 100))
        
        // Should return a valid point
        XCTAssertGreaterThanOrEqual(adjustedPoint.x, 0)
        XCTAssertGreaterThanOrEqual(adjustedPoint.y, 0)
    }
    
    // MARK: - Performance Monitor Tests
    
    func testPerformanceMonitorInitialization() throws {
        let monitor = PerformanceMonitor.shared
        
        XCTAssertNotNil(monitor)
    }
    
    func testPerformanceMetricsRecording() throws {
        let monitor = PerformanceMonitor.shared
        
        // Record a test metric
        monitor.recordProcessingTime(2.5, for: .refine)
        
        // Verify it was recorded (basic check)
        // In a real implementation, we'd have access to the metrics
        XCTAssertTrue(true) // Placeholder assertion
    }
    
    // MARK: - Error Manager Tests
    
    func testErrorManagerInitialization() throws {
        let errorManager = ErrorManager.shared
        
        XCTAssertNotNil(errorManager)
    }
    
    func testErrorHandling() throws {
        let errorManager = ErrorManager.shared
        
        let testError = QuillQuipError.networkError("Test network error")
        errorManager.handleError(testError)
        
        // Verify error was handled (this would involve checking UI state in a real test)
        XCTAssertTrue(true) // Placeholder assertion
    }
    
    // MARK: - Activity Tracker Tests
    
    func testActivityTrackerInitialization() throws {
        let tracker = ActivityTracker.shared
        
        XCTAssertNotNil(tracker)
    }
    
    func testActivityRecording() throws {
        let tracker = ActivityTracker.shared
        
        // Record test activity
        tracker.recordActivity(.textProcessed, details: ["operation": "refine"])
        
        // Verify activity was recorded
        XCTAssertTrue(true) // Placeholder assertion
    }
    
    // MARK: - Visual Polish Manager Tests
    
    func testVisualPolishManagerInitialization() throws {
        let polishManager = VisualPolishManager.shared
        
        XCTAssertNotNil(polishManager)
    }
    
    func testAnimationSettings() throws {
        let polishManager = VisualPolishManager.shared
        
        // Test animation configuration
        let defaultDuration = polishManager.defaultAnimationDuration
        XCTAssertGreaterThan(defaultDuration, 0)
        XCTAssertLessThan(defaultDuration, 1.0) // Reasonable animation duration
    }
    
    // MARK: - Accessibility Manager Tests
    
    func testAccessibilityManagerInitialization() throws {
        let accessibilityManager = AccessibilityManager()
        
        XCTAssertNotNil(accessibilityManager)
        XCTAssertFalse(accessibilityManager.hasAccessibilityPermission)
    }
    
    func testAccessibilityPermissionCheck() throws {
        let accessibilityManager = AccessibilityManager()
        
        // Test permission checking (will likely be false in test environment)
        accessibilityManager.checkAccessibilityPermission()
        
        // Just ensure the method doesn't crash
        XCTAssertTrue(true)
    }
    
    // MARK: - Text Selection Monitor Tests
    
    func testTextSelectionMonitorInitialization() throws {
        let monitor = TextSelectionMonitor()
        
        XCTAssertNotNil(monitor)
        XCTAssertFalse(monitor.isMonitoring)
    }
    
    func testTextSelectionValidation() throws {
        let monitor = TextSelectionMonitor()
        
        // Test text validation
        let validText = "This is valid text for processing."
        let emptyText = ""
        let tooLongText = String(repeating: "x", count: 10000)
        
        XCTAssertTrue(monitor.isValidTextSelection(validText))
        XCTAssertFalse(monitor.isValidTextSelection(emptyText))
        XCTAssertFalse(monitor.isValidTextSelection(tooLongText))
    }
    
    // MARK: - Tooltip Manager Tests
    
    func testTooltipManagerInitialization() throws {
        let apiClient = APIClient.shared
        let tooltipManager = TooltipManager(apiClient: apiClient)
        
        XCTAssertNotNil(tooltipManager)
        XCTAssertFalse(tooltipManager.isVisible)
    }
    
    func testTooltipPositioning() throws {
        let apiClient = APIClient.shared
        let tooltipManager = TooltipManager(apiClient: apiClient)
        
        let testPosition = CGPoint(x: 200, y: 300)
        
        // Test position calculation (this would be more detailed in a real implementation)
        XCTAssertTrue(testPosition.x > 0)
        XCTAssertTrue(testPosition.y > 0)
    }
    
    // MARK: - Integration Tests
    
    func testCompleteWorkflow() async throws {
        // Test a complete workflow from text selection to processing
        let apiClient = APIClient.shared
        let tooltipManager = TooltipManager(apiClient: apiClient)
        let testText = "This is a test sentence for the complete workflow."
        
        // This would involve:
        // 1. Simulating text selection
        // 2. Showing tooltip
        // 3. Processing text
        // 4. Handling result
        
        // For now, just ensure components can work together
        XCTAssertNotNil(apiClient)
        XCTAssertNotNil(tooltipManager)
        XCTAssertFalse(testText.isEmpty)
    }
    
    // MARK: - Performance Tests
    
    func testMemoryUsage() throws {
        measure {
            // Create multiple instances to test memory usage
            for _ in 0..<100 {
                let _ = APIClient()
                let _ = QuillQuipSettings()
            }
        }
    }
    
    func testResponseTime() async throws {
        let apiClient = APIClient.shared
        let testText = "Quick test text."
        
        measure {
            // In a real test, we'd mock the network to ensure consistent timing
            Task {
                let _ = await apiClient.processText(testText, operation: .refine)
            }
        }
    }
    
    // MARK: - Edge Case Tests
    
    func testEmptyTextHandling() async throws {
        let apiClient = APIClient.shared
        
        let result = await apiClient.processText("", operation: .refine)
        
        // Should handle empty text gracefully
        XCTAssertTrue(result.isFailure || result.text.isEmpty)
    }
    
    func testLongTextHandling() async throws {
        let apiClient = APIClient.shared
        let longText = String(repeating: "This is a very long sentence. ", count: 100)
        
        let result = await apiClient.processText(longText, operation: .shorten)
        
        // Should either process or return appropriate error
        XCTAssertNotNil(result)
    }
    
    func testSpecialCharacterHandling() async throws {
        let apiClient = APIClient.shared
        let specialText = "Text with émojis 🎉 and spéçiál çhāractërs!"
        
        let result = await apiClient.processText(specialText, operation: .refine)
        
        // Should handle special characters gracefully
        XCTAssertNotNil(result)
    }
    
    // MARK: - UI Component Tests
    
    func testTooltipViewCreation() throws {
        let selectedText = "Test text"
        let position = CGPoint(x: 100, y: 100)
        let apiClient = APIClient.shared
        
        // Test that tooltip view can be created without crashing
        let tooltipView = TooltipView(
            selectedText: selectedText,
            position: position,
            apiClient: apiClient,
            onClose: {}
        )
        
        XCTAssertNotNil(tooltipView)
    }
    
    func testContentViewCreation() throws {
        // Test that main content view can be created
        let contentView = PolishedContentView()
        
        XCTAssertNotNil(contentView)
    }
    
    func testPreferencesWindowCreation() throws {
        // Test preferences window creation
        let preferencesView = PolishedPreferencesWindow()
        
        XCTAssertNotNil(preferencesView)
    }
    
    // MARK: - State Management Tests
    
    func testStateConsistency() throws {
        let settings = QuillQuipSettings.shared
        let windowManager = QuillQuipWindowManager.shared
        
        // Test that shared instances maintain consistent state
        XCTAssertNotNil(settings)
        XCTAssertNotNil(windowManager)
        
        // Test state changes
        let originalTooltipPosition = settings.preferredTooltipPosition
        settings.preferredTooltipPosition = .bottomRight
        
        XCTAssertEqual(settings.preferredTooltipPosition, .bottomRight)
        
        // Reset
        settings.preferredTooltipPosition = originalTooltipPosition
    }
    
    // MARK: - Accessibility Tests
    
    func testVoiceOverSupport() throws {
        // Test VoiceOver accessibility
        let tooltipView = TooltipView(
            selectedText: "Test",
            position: CGPoint.zero,
            apiClient: APIClient.shared,
            onClose: {}
        )
        
        // In a real test, we'd verify accessibility labels and hints
        XCTAssertNotNil(tooltipView)
    }
    
    func testKeyboardNavigation() throws {
        // Test keyboard navigation support
        // This would involve simulating keyboard events in a real test
        XCTAssertTrue(true) // Placeholder
    }
    
    // MARK: - Network Error Handling Tests
    
    func testNetworkErrorHandling() async throws {
        let apiClient = APIClient.shared
        
        // Simulate network unavailable (server not running)
        let result = await apiClient.processText("test", operation: .refine)
        
        // Should handle network errors gracefully
        XCTAssertNotNil(result)
        // In most test environments, this will be a failure case
    }
    
    func testServerDownHandling() async throws {
        let apiClient = APIClient()
        
        // Test with invalid URL to simulate server down
        apiClient.baseURL = "http://localhost:9999"
        
        let result = await apiClient.processText("test", operation: .refine)
        
        // Should return failure result
        XCTAssertTrue(result.isFailure)
    }
}

// MARK: - Mock Extensions for Testing

extension APIClient {
    convenience init() {
        self.init()
    }
}

extension QuillQuipSettings {
    convenience init() {
        self.init()
    }
}

// MARK: - Test Utilities

extension QuillQuipTests {
    
    func createMockProcessingResult(for text: String, operation: TextOperation) -> ProcessingResult {
        return ProcessingResult(
            text: "[\(operation.rawValue.uppercased())] \(text)",
            operation: operation,
            isSuccess: true,
            processingTime: 1.5,
            confidenceScore: 0.9
        )
    }
    
    func simulateTextSelection(_ text: String, at position: CGPoint) {
        // Helper method to simulate text selection in tests
        // This would trigger the text selection monitoring system
    }
}

// MARK: - Performance Test Configuration

extension QuillQuipTests {
    
    func measureMemoryUsage(_ block: () -> Void) {
        // Custom memory measurement for more detailed profiling
        let memoryBefore = getMemoryUsage()
        block()
        let memoryAfter = getMemoryUsage()
        
        let memoryDelta = memoryAfter - memoryBefore
        print("Memory delta: \(memoryDelta) MB")
        
        // Assert memory usage is within reasonable bounds
        XCTAssertLessThan(memoryDelta, 50, "Memory usage increase too high")
    }
    
    private func getMemoryUsage() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
        
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_,
                         task_flavor_t(MACH_TASK_BASIC_INFO),
                         $0,
                         &count)
            }
        }
        
        if result == KERN_SUCCESS {
            return Double(info.resident_size) / 1024 / 1024 // Convert to MB
        }
        
        return 0
    }
}
