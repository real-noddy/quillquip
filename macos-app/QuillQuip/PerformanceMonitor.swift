//
//  PerformanceMonitor.swift
//  QuillQuip
//
//  Phase 6: Performance monitoring and debugging tools
//

import SwiftUI
import Foundation
import os.log

// MARK: - Performance Metrics

struct PerformanceMetrics: Codable {
    let timestamp: Date
    let memoryUsage: MemoryMetrics
    let apiMetrics: APIMetrics
    let systemMetrics: SystemMetrics
    let appMetrics: AppMetrics
    
    var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: timestamp)
    }
}

struct MemoryMetrics: Codable {
    let appMemoryMB: Double
    let systemMemoryMB: Double
    let availableMemoryMB: Double
    let memoryPressure: MemoryPressure
    
    enum MemoryPressure: String, Codable {
        case normal = "Normal"
        case warning = "Warning"
        case critical = "Critical"
        
        var color: Color {
            switch self {
            case .normal: return .green
            case .warning: return .orange
            case .critical: return .red
            }
        }
    }
}

struct APIMetrics: Codable {
    let averageResponseTime: TimeInterval
    let successRate: Double
    let totalRequests: Int
    let failedRequests: Int
    let timeoutCount: Int
    let lastResponseTime: TimeInterval?
    
    var formattedSuccessRate: String {
        return String(format: "%.1f%%", successRate * 100)
    }
    
    var formattedAvgResponseTime: String {
        return String(format: "%.2fs", averageResponseTime)
    }
}

struct SystemMetrics: Codable {
    let cpuUsage: Double
    let thermalState: ThermalState
    let batteryLevel: Double?
    let powerSource: PowerSource
    
    enum ThermalState: String, Codable {
        case nominal = "Nominal"
        case fair = "Fair"
        case serious = "Serious"
        case critical = "Critical"
        
        var color: Color {
            switch self {
            case .nominal: return .green
            case .fair: return .yellow
            case .serious: return .orange
            case .critical: return .red
            }
        }
    }
    
    enum PowerSource: String, Codable {
        case battery = "Battery"
        case adapter = "Adapter"
        case unknown = "Unknown"
    }
}

struct AppMetrics: Codable {
    let uptime: TimeInterval
    let tooltipShowCount: Int
    let textProcessingCount: Int
    let errorCount: Int
    let crashCount: Int
    
    var formattedUptime: String {
        let hours = Int(uptime) / 3600
        let minutes = (Int(uptime) % 3600) / 60
        let seconds = Int(uptime) % 60
        
        if hours > 0 {
            return String(format: "%dh %dm %ds", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }
}

// MARK: - Performance Monitor

class PerformanceMonitor: ObservableObject {
    @Published var currentMetrics: PerformanceMetrics?
    @Published var isMonitoring = false
    @Published var metricsHistory: [PerformanceMetrics] = []
    
    private var monitoringTimer: Timer?
    private var startTime = Date()
    private let logger = Logger(subsystem: "com.quillquip.performance", category: "monitoring")
    
    // Counters
    private var tooltipShowCount = 0
    private var textProcessingCount = 0
    private var errorCount = 0
    private var crashCount = 0
    
    // API tracking
    private var apiResponseTimes: [TimeInterval] = []
    private var apiSuccessCount = 0
    private var apiFailureCount = 0
    private var apiTimeoutCount = 0
    
    static let shared = PerformanceMonitor()
    
    private init() {
        setupNotificationObservers()
        
        // Auto-start monitoring if enabled in settings
        if QuillQuipSettings.shared.enablePerformanceMonitoring {
            startMonitoring()
        }
    }
    
    deinit {
        stopMonitoring()
    }
    
    // MARK: - Monitoring Control
    
    func startMonitoring() {
        guard !isMonitoring else { return }
        
        isMonitoring = true
        startTime = Date()
        
        // Collect metrics every 30 seconds
        monitoringTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            self?.collectMetrics()
        }
        
        // Collect initial metrics
        collectMetrics()
        
        logger.info("Performance monitoring started")
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        
        isMonitoring = false
        monitoringTimer?.invalidate()
        monitoringTimer = nil
        
        logger.info("Performance monitoring stopped")
    }
    
    func toggleMonitoring() {
        if isMonitoring {
            stopMonitoring()
        } else {
            startMonitoring()
        }
    }
    
    // MARK: - Metrics Collection
    
    private func collectMetrics() {
        let metrics = PerformanceMetrics(
            timestamp: Date(),
            memoryUsage: collectMemoryMetrics(),
            apiMetrics: collectAPIMetrics(),
            systemMetrics: collectSystemMetrics(),
            appMetrics: collectAppMetrics()
        )
        
        DispatchQueue.main.async {
            self.currentMetrics = metrics
            self.metricsHistory.insert(metrics, at: 0)
            
            // Keep only last 100 entries
            if self.metricsHistory.count > 100 {
                self.metricsHistory = Array(self.metricsHistory.prefix(100))
            }
        }
        
        // Log critical issues
        logCriticalIssues(metrics)
        
        // Save to persistent storage periodically
        saveMetricsHistory()
    }
    
    private func collectMemoryMetrics() -> MemoryMetrics {
        let appMemory = getAppMemoryUsage()
        let systemMemory = getSystemMemoryInfo()
        
        return MemoryMetrics(
            appMemoryMB: appMemory,
            systemMemoryMB: systemMemory.total,
            availableMemoryMB: systemMemory.available,
            memoryPressure: determineMemoryPressure(systemMemory)
        )
    }
    
    private func collectAPIMetrics() -> APIMetrics {
        let totalRequests = apiSuccessCount + apiFailureCount
        let successRate = totalRequests > 0 ? Double(apiSuccessCount) / Double(totalRequests) : 0.0
        let avgResponseTime = apiResponseTimes.isEmpty ? 0.0 : apiResponseTimes.reduce(0, +) / Double(apiResponseTimes.count)
        
        return APIMetrics(
            averageResponseTime: avgResponseTime,
            successRate: successRate,
            totalRequests: totalRequests,
            failedRequests: apiFailureCount,
            timeoutCount: apiTimeoutCount,
            lastResponseTime: apiResponseTimes.last
        )
    }
    
    private func collectSystemMetrics() -> SystemMetrics {
        return SystemMetrics(
            cpuUsage: getCPUUsage(),
            thermalState: getThermalState(),
            batteryLevel: getBatteryLevel(),
            powerSource: getPowerSource()
        )
    }
    
    private func collectAppMetrics() -> AppMetrics {
        return AppMetrics(
            uptime: Date().timeIntervalSince(startTime),
            tooltipShowCount: tooltipShowCount,
            textProcessingCount: textProcessingCount,
            errorCount: errorCount,
            crashCount: crashCount
        )
    }
    
    // MARK: - System Information Collection
    
    private func getAppMemoryUsage() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        
        if kerr == KERN_SUCCESS {
            return Double(info.resident_size) / 1024.0 / 1024.0 // Convert to MB
        }
        
        return 0.0
    }
    
    private func getSystemMemoryInfo() -> (total: Double, available: Double) {
        var size: size_t = 0
        
        // Get total memory
        size = MemoryLayout<UInt64>.size
        var totalMemory: UInt64 = 0
        sysctlbyname("hw.memsize", &totalMemory, &size, nil, 0)
        
        // Get available memory (simplified)
        var vm_stat = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        
        let kernResult = withUnsafeMutablePointer(to: &vm_stat) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        
        if kernResult == KERN_SUCCESS {
            let pageSize = vm_kernel_page_size
            let freeMemory = UInt64(vm_stat.free_count) * UInt64(pageSize)
            
            return (
                total: Double(totalMemory) / 1024.0 / 1024.0,
                available: Double(freeMemory) / 1024.0 / 1024.0
            )
        }
        
        return (total: 0.0, available: 0.0)
    }
    
    private func determineMemoryPressure(_ systemMemory: (total: Double, available: Double)) -> MemoryMetrics.MemoryPressure {
        let availablePercentage = systemMemory.available / systemMemory.total
        
        if availablePercentage < 0.1 {
            return .critical
        } else if availablePercentage < 0.25 {
            return .warning
        } else {
            return .normal
        }
    }
    
    private func getCPUUsage() -> Double {
        var cpuInfo: processor_info_array_t!
        var cpuMsgCount: mach_msg_type_number_t = 0
        var ncpu: natural_t = 0
        
        let result = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &ncpu, &cpuInfo, &cpuMsgCount)
        
        if result == KERN_SUCCESS {
            // Simplified CPU usage calculation
            // In a real implementation, you'd need to track deltas between measurements
            return 0.0 // Placeholder
        }
        
        return 0.0
    }
    
    private func getThermalState() -> SystemMetrics.ThermalState {
        let thermalState = ProcessInfo.processInfo.thermalState
        
        switch thermalState {
        case .nominal:
            return .nominal
        case .fair:
            return .fair
        case .serious:
            return .serious
        case .critical:
            return .critical
        @unknown default:
            return .nominal
        }
    }
    
    private func getBatteryLevel() -> Double? {
        // This would require IOKit to get actual battery information
        // Simplified implementation
        return nil
    }
    
    private func getPowerSource() -> SystemMetrics.PowerSource {
        // This would require IOKit to get actual power source information
        // Simplified implementation
        return .unknown
    }
    
    // MARK: - Event Tracking
    
    func trackTooltipShow() {
        tooltipShowCount += 1
        logger.debug("Tooltip show tracked (total: \(self.tooltipShowCount))")
    }
    
    func trackTextProcessing() {
        textProcessingCount += 1
        logger.debug("Text processing tracked (total: \(self.textProcessingCount))")
    }
    
    func trackAPIResponse(responseTime: TimeInterval, success: Bool, timeout: Bool = false) {
        apiResponseTimes.append(responseTime)
        
        // Keep only recent response times
        if apiResponseTimes.count > 100 {
            apiResponseTimes = Array(apiResponseTimes.suffix(100))
        }
        
        if timeout {
            apiTimeoutCount += 1
        } else if success {
            apiSuccessCount += 1
        } else {
            apiFailureCount += 1
        }
        
        logger.debug("API response tracked: \(responseTime)s, success: \(success), timeout: \(timeout)")
    }
    
    func trackError() {
        errorCount += 1
        logger.warning("Error tracked (total: \(self.errorCount))")
    }
    
    func trackCrash() {
        crashCount += 1
        logger.error("Crash tracked (total: \(self.crashCount))")
    }
    
    // MARK: - Notification Observers
    
    private func setupNotificationObservers() {
        // Track tooltip shows
        NotificationCenter.default.addObserver(
            forName: .tooltipDidShow,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.trackTooltipShow()
        }
        
        // Track text processing
        NotificationCenter.default.addObserver(
            forName: .textSelected,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.trackTextProcessing()
        }
        
        // Track errors
        NotificationCenter.default.addObserver(
            forName: .quillQuipErrorOccurred,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.trackError()
        }
        
        // Settings changes
        NotificationCenter.default.addObserver(
            forName: .settingsChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            let settings = QuillQuipSettings.shared
            if settings.enablePerformanceMonitoring && !(self?.isMonitoring ?? false) {
                self?.startMonitoring()
            } else if !settings.enablePerformanceMonitoring && (self?.isMonitoring ?? false) {
                self?.stopMonitoring()
            }
        }
    }
    
    // MARK: - Analysis and Reporting
    
    func getPerformanceReport() -> PerformanceReport {
        guard let current = currentMetrics else {
            return PerformanceReport(
                overallHealth: .unknown,
                issues: [],
                recommendations: [],
                summary: "No performance data available"
            )
        }
        
        var issues: [PerformanceIssue] = []
        var recommendations: [String] = []
        
        // Analyze memory usage
        if current.memoryUsage.memoryPressure == .critical {
            issues.append(.highMemoryUsage(current.memoryUsage.appMemoryMB))
            recommendations.append("Restart QuillQuip to free up memory")
        }
        
        // Analyze API performance
        if current.apiMetrics.averageResponseTime > 5.0 {
            issues.append(.slowAPIResponse(current.apiMetrics.averageResponseTime))
            recommendations.append("Check backend performance or increase timeout")
        }
        
        if current.apiMetrics.successRate < 0.8 {
            issues.append(.lowSuccessRate(current.apiMetrics.successRate))
            recommendations.append("Check backend connection and logs")
        }
        
        // Analyze system metrics
        if current.systemMetrics.thermalState == .critical {
            issues.append(.thermalThrottling)
            recommendations.append("Allow your Mac to cool down")
        }
        
        // Determine overall health
        let overallHealth: PerformanceHealth
        if issues.contains(where: { $0.severity == .critical }) {
            overallHealth = .critical
        } else if issues.contains(where: { $0.severity == .warning }) {
            overallHealth = .warning
        } else if issues.isEmpty {
            overallHealth = .good
        } else {
            overallHealth = .fair
        }
        
        let summary = generateSummary(health: overallHealth, metrics: current)
        
        return PerformanceReport(
            overallHealth: overallHealth,
            issues: issues,
            recommendations: recommendations,
            summary: summary
        )
    }
    
    private func generateSummary(health: PerformanceHealth, metrics: PerformanceMetrics) -> String {
        switch health {
        case .good:
            return "QuillQuip is performing well. Memory usage: \(String(format: "%.1f", metrics.memoryUsage.appMemoryMB))MB, API response time: \(metrics.apiMetrics.formattedAvgResponseTime)"
        case .fair:
            return "QuillQuip is performing adequately with minor issues."
        case .warning:
            return "QuillQuip has some performance issues that should be addressed."
        case .critical:
            return "QuillQuip has critical performance issues requiring immediate attention."
        case .unknown:
            return "Performance status unknown - insufficient data."
        }
    }
    
    private func logCriticalIssues(_ metrics: PerformanceMetrics) {
        if metrics.memoryUsage.memoryPressure == .critical {
            logger.critical("Critical memory pressure detected: \(metrics.memoryUsage.appMemoryMB)MB app usage")
        }
        
        if metrics.apiMetrics.averageResponseTime > 10.0 {
            logger.critical("Very slow API responses: \(metrics.apiMetrics.averageResponseTime)s average")
        }
        
        if metrics.systemMetrics.thermalState == .critical {
            logger.critical("System thermal throttling detected")
        }
    }
    
    // MARK: - Persistence
    
    private func saveMetricsHistory() {
        // Save metrics history to file (simplified)
        do {
            let data = try JSONEncoder().encode(metricsHistory)
            let url = getMetricsFileURL()
            try data.write(to: url)
        } catch {
            logger.error("Failed to save metrics history: \(error.localizedDescription)")
        }
    }
    
    private func loadMetricsHistory() {
        do {
            let url = getMetricsFileURL()
            let data = try Data(contentsOf: url)
            metricsHistory = try JSONDecoder().decode([PerformanceMetrics].self, from: data)
        } catch {
            logger.info("No existing metrics history found")
            metricsHistory = []
        }
    }
    
    private func getMetricsFileURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let quillQuipDir = appSupport.appendingPathComponent("QuillQuip")
        
        try? FileManager.default.createDirectory(at: quillQuipDir, withIntermediateDirectories: true)
        
        return quillQuipDir.appendingPathComponent("performance_metrics.json")
    }
    
    // MARK: - Debug Information
    
    func getDebugInfo() -> [String: Any] {
        return [
            "isMonitoring": isMonitoring,
            "metricsCount": metricsHistory.count,
            "uptime": Date().timeIntervalSince(startTime),
            "tooltipShows": tooltipShowCount,
            "textProcessing": textProcessingCount,
            "errors": errorCount,
            "apiSuccess": apiSuccessCount,
            "apiFailures": apiFailureCount,
            "apiTimeouts": apiTimeoutCount
        ]
    }
}

// MARK: - Supporting Types

enum PerformanceHealth {
    case good, fair, warning, critical, unknown
    
    var color: Color {
        switch self {
        case .good: return .green
        case .fair: return .blue
        case .warning: return .orange
        case .critical: return .red
        case .unknown: return .gray
        }
    }
    
    var icon: String {
        switch self {
        case .good: return "checkmark.circle.fill"
        case .fair: return "info.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .critical: return "xmark.circle.fill"
        case .unknown: return "questionmark.circle.fill"
        }
    }
}

enum PerformanceIssue {
    case highMemoryUsage(Double)
    case slowAPIResponse(TimeInterval)
    case lowSuccessRate(Double)
    case thermalThrottling
    case frequentErrors(Int)
    
    var severity: IssueSeverity {
        switch self {
        case .highMemoryUsage(let mb):
            return mb > 1000 ? .critical : .warning
        case .slowAPIResponse(let time):
            return time > 10.0 ? .critical : .warning
        case .lowSuccessRate(let rate):
            return rate < 0.5 ? .critical : .warning
        case .thermalThrottling:
            return .critical
        case .frequentErrors(let count):
            return count > 10 ? .critical : .warning
        }
    }
    
    var description: String {
        switch self {
        case .highMemoryUsage(let mb):
            return "High memory usage: \(String(format: "%.1f", mb))MB"
        case .slowAPIResponse(let time):
            return "Slow API responses: \(String(format: "%.1f", time))s average"
        case .lowSuccessRate(let rate):
            return "Low API success rate: \(String(format: "%.1f%%", rate * 100))"
        case .thermalThrottling:
            return "System thermal throttling detected"
        case .frequentErrors(let count):
            return "Frequent errors: \(count) recent errors"
        }
    }
    
    enum IssueSeverity {
        case warning, critical
    }
}

struct PerformanceReport {
    let overallHealth: PerformanceHealth
    let issues: [PerformanceIssue]
    let recommendations: [String]
    let summary: String
}
