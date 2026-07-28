//
//  TextReplacementTester.swift
//  QuillQuip
//
//  Phase 5: Testing utility for text replacement functionality across applications
//

import Foundation
import AppKit
import ApplicationServices

class TextReplacementTester {
    
    private let textReplacementEngine = TextReplacementEngine()
    private let applicationDetector = ApplicationDetector()
    
    struct TestResult {
        let applicationName: String
        let bundleIdentifier: String
        let testText: String
        let replacementText: String
        let success: Bool
        let strategy: String?
        let error: String?
        let timestamp: Date
        
        var description: String {
            let status = success ? "✅ SUCCESS" : "❌ FAILED"
            let strategyInfo = strategy.map { " using \($0)" } ?? ""
            let errorInfo = error.map { " - Error: \($0)" } ?? ""
            
            return "\(status): \(applicationName)\(strategyInfo)\(errorInfo)"
        }
    }
    
    private let testApplications = [
        "com.apple.TextEdit",
        "com.apple.Pages",
        "com.apple.Safari",
        "com.google.Chrome",
        "com.apple.MobileSMS",
        "com.apple.dt.Xcode",
        "com.microsoft.VSCode",
        "com.apple.Terminal",
        "com.apple.mail",
        "com.apple.Notes"
    ]
    
    private let testTexts = [
        "Hello world",
        "This is a test sentence.",
        "Quick brown fox jumps over the lazy dog.",
        "Testing 123 with numbers and symbols!",
        "Multi-line\ntext\nwith\nbreaks"
    ]
    
    // MARK: - Public Methods
    
    /// Run comprehensive tests across multiple applications
    func runComprehensiveTests() async -> [TestResult] {
        print("🧪 Starting comprehensive text replacement tests...")
        
        var results: [TestResult] = []
        
        // Test current focused application
        if let currentResult = await testCurrentApplication() {
            results.append(currentResult)
        }
        
        // Test application detection capabilities
        testApplicationDetection()
        
        // Test replacement strategies
        await testReplacementStrategies()
        
        print("📊 Test completed. Results:")
        for result in results {
            print("  \(result.description)")
        }
        
        return results
    }
    
    /// Test text replacement in the currently focused application
    func testCurrentApplication() async -> TestResult? {
        print("🎯 Testing current application...")
        
        // Get current application
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            print("❌ No frontmost application found")
            return nil
        }
        
        let appCapability = applicationDetector.detectCapabilities(for: frontmostApp)
        print("📱 Current app: \(appCapability.name) (\(appCapability.type.displayName))")
        
        // Test with sample text
        let testText = "This is a QuillQuip test"
        let replacementText = "This text was replaced by QuillQuip!"
        
        // First, we need to simulate text selection
        // In a real scenario, this would be done by the user
        print("⚠️  Please select some text in \(appCapability.name) before running this test")
        
        let result = await textReplacementEngine.replaceSelectedText(with: replacementText)
        
        return TestResult(
            applicationName: appCapability.name,
            bundleIdentifier: appCapability.bundleIdentifier,
            testText: testText,
            replacementText: replacementText,
            success: result.success,
            strategy: result.strategy,
            error: result.error,
            timestamp: Date()
        )
    }
    
    /// Test application detection capabilities
    func testApplicationDetection() {
        print("🔍 Testing application detection...")
        
        // Test with running applications
        let runningApps = NSWorkspace.shared.runningApplications
        var detectionResults: [(String, ApplicationCapability)] = []
        
        for app in runningApps {
            if let bundleId = app.bundleIdentifier,
               !bundleId.isEmpty,
               app.activationPolicy == .regular {
                
                let capability = applicationDetector.detectCapabilities(for: app)
                detectionResults.append((bundleId, capability))
            }
        }
        
        print("📊 Application detection results:")
        for (bundleId, capability) in detectionResults.prefix(10) {
            let confidence = Int(capability.confidence * 100)
            print("  \(capability.name): \(capability.type.displayName) (\(confidence)% confidence)")
        }
        
        // Test specific known applications
        print("\n🎯 Testing known application patterns:")
        let knownApps = applicationDetector.getAllKnownApplications()
        for (bundleId, appType) in knownApps.prefix(5) {
            print("  \(bundleId): \(appType.displayName)")
        }
    }
    
    /// Test different replacement strategies
    func testReplacementStrategies() async {
        print("🔄 Testing replacement strategies...")
        
        // Test if we can replace text at all
        let canReplace = await textReplacementEngine.canReplaceCurrentSelection()
        print("📝 Can replace current selection: \(canReplace ? "✅ Yes" : "❌ No")")
        
        // Get current element info
        if let elementInfo = await textReplacementEngine.getCurrentElementInfo() {
            print("📋 Current element info:")
            print("  - Application: \(elementInfo.applicationName)")
            print("  - Role: \(elementInfo.role ?? "Unknown")")
            print("  - Editable: \(elementInfo.isEditable ? "✅ Yes" : "❌ No")")
            print("  - Secure: \(elementInfo.isSecure ? "🔒 Yes" : "🔓 No")")
            
            if let selectedRange = elementInfo.selectedRange {
                print("  - Selection range: \(selectedRange.location) - \(selectedRange.location + selectedRange.length)")
            }
        }
        
        // Test replacement engine stats
        let stats = textReplacementEngine.getReplacementStats()
        print("📈 Replacement engine stats:")
        for (key, value) in stats {
            print("  - \(key): \(value)")
        }
    }
    
    /// Test undo functionality
    func testUndoFunctionality() async -> Bool {
        print("↩️ Testing undo functionality...")
        
        // First perform a replacement
        let testText = "Undo test text"
        let result = await textReplacementEngine.replaceSelectedText(with: testText)
        
        guard result.success else {
            print("❌ Cannot test undo - replacement failed")
            return false
        }
        
        // Wait a bit
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        // Try to undo
        let undoSuccess = await textReplacementEngine.undoLastReplacement()
        
        print("↩️ Undo result: \(undoSuccess ? "✅ Success" : "❌ Failed")")
        return undoSuccess
    }
    
    /// Get detailed compatibility report for current application
    func getCompatibilityReport() -> [String: Any] {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            return ["error": "No frontmost application"]
        }
        
        let capability = applicationDetector.detectCapabilities(for: frontmostApp)
        let compatibilityScore = applicationDetector.getCompatibilityScore(for: frontmostApp)
        let isRecommended = applicationDetector.isTextReplacementRecommended(for: frontmostApp)
        
        return [
            "application": [
                "name": capability.name,
                "bundleIdentifier": capability.bundleIdentifier,
                "type": capability.type.displayName,
                "version": capability.version ?? "Unknown"
            ],
            "compatibility": [
                "score": compatibilityScore,
                "confidence": capability.confidence,
                "isRecommended": isRecommended,
                "isWellSupported": capability.isWellSupported
            ],
            "features": capability.features.map { $0.rawValue },
            "preferredStrategies": capability.preferredStrategies,
            "specialHandling": capability.specialHandling,
            "detectionStats": applicationDetector.getDetectionStats()
        ]
    }
    
    /// Run a quick smoke test
    func runSmokeTest() async -> Bool {
        print("💨 Running smoke test...")
        
        // Test basic functionality
        let canReplace = await textReplacementEngine.canReplaceCurrentSelection()
        print("1. Can replace text: \(canReplace ? "✅" : "❌")")
        
        // Test application detection
        let currentApp = applicationDetector.detectCurrentApplicationCapabilities()
        print("2. Application detection: \(currentApp != nil ? "✅" : "❌")")
        
        // Test API availability
        let elementInfo = await textReplacementEngine.getCurrentElementInfo()
        print("3. Element info available: \(elementInfo != nil ? "✅" : "❌")")
        
        let allPassed = canReplace && currentApp != nil && elementInfo != nil
        print("💨 Smoke test: \(allPassed ? "✅ PASSED" : "❌ FAILED")")
        
        return allPassed
    }
    
    /// Performance test for text replacement
    func runPerformanceTest() async {
        print("⚡ Running performance test...")
        
        let iterations = 5
        var durations: [TimeInterval] = []
        
        for i in 1...iterations {
            let startTime = Date()
            
            // Test replacement capability check
            _ = await textReplacementEngine.canReplaceCurrentSelection()
            _ = await textReplacementEngine.getCurrentElementInfo()
            
            let duration = Date().timeIntervalSince(startTime)
            durations.append(duration)
            
            print("  Iteration \(i): \(String(format: "%.3f", duration))s")
        }
        
        let avgDuration = durations.reduce(0, +) / Double(durations.count)
        let maxDuration = durations.max() ?? 0
        let minDuration = durations.min() ?? 0
        
        print("⚡ Performance results:")
        print("  Average: \(String(format: "%.3f", avgDuration))s")
        print("  Min: \(String(format: "%.3f", minDuration))s")
        print("  Max: \(String(format: "%.3f", maxDuration))s")
    }
}

// MARK: - Test Runner Extension

extension TextReplacementTester {
    
    /// Run all tests in sequence
    func runAllTests() async {
        print("🚀 Starting comprehensive QuillQuip text replacement tests")
        print("=" * 60)
        
        // Smoke test
        let smokeTestPassed = await runSmokeTest()
        if !smokeTestPassed {
            print("❌ Smoke test failed - aborting further tests")
            return
        }
        
        print("\n" + "=" * 60)
        
        // Application detection test
        testApplicationDetection()
        
        print("\n" + "=" * 60)
        
        // Strategy test
        await testReplacementStrategies()
        
        print("\n" + "=" * 60)
        
        // Performance test
        await runPerformanceTest()
        
        print("\n" + "=" * 60)
        
        // Compatibility report
        let report = getCompatibilityReport()
        print("📊 Compatibility Report:")
        if let app = report["application"] as? [String: Any] {
            print("  Application: \(app["name"] ?? "Unknown")")
        }
        if let compatibility = report["compatibility"] as? [String: Any] {
            print("  Compatibility Score: \(compatibility["score"] ?? 0)")
            print("  Recommended: \(compatibility["isRecommended"] ?? false)")
        }
        
        print("\n" + "=" * 60)
        print("✅ All tests completed!")
    }
}

// MARK: - Debug Menu Integration

extension TextReplacementTester {
    
    /// Create a debug menu for testing
    static func createDebugMenu() -> NSMenu {
        let menu = NSMenu(title: "QuillQuip Debug")
        let tester = TextReplacementTester()
        
        // Smoke test
        let smokeTestItem = NSMenuItem(title: "Run Smoke Test", action: #selector(runSmokeTestAction), keyEquivalent: "")
        smokeTestItem.target = tester
        menu.addItem(smokeTestItem)
        
        // Compatibility report
        let compatibilityItem = NSMenuItem(title: "Compatibility Report", action: #selector(showCompatibilityReport), keyEquivalent: "")
        compatibilityItem.target = tester
        menu.addItem(compatibilityItem)
        
        // Performance test
        let performanceItem = NSMenuItem(title: "Performance Test", action: #selector(runPerformanceTestAction), keyEquivalent: "")
        performanceItem.target = tester
        menu.addItem(performanceItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Full test suite
        let fullTestItem = NSMenuItem(title: "Run All Tests", action: #selector(runAllTestsAction), keyEquivalent: "")
        fullTestItem.target = tester
        menu.addItem(fullTestItem)
        
        return menu
    }
    
    @objc private func runSmokeTestAction() {
        Task {
            await runSmokeTest()
        }
    }
    
    @objc private func showCompatibilityReport() {
        let report = getCompatibilityReport()
        print("📊 Compatibility Report: \(report)")
    }
    
    @objc private func runPerformanceTestAction() {
        Task {
            await runPerformanceTest()
        }
    }
    
    @objc private func runAllTestsAction() {
        Task {
            await runAllTests()
        }
    }
}

// MARK: - String Extension for Formatting

private extension String {
    static func * (left: String, right: Int) -> String {
        return String(repeating: left, count: right)
    }
}
