//
//  ActivityTracker.swift
//  QuillQuip
//
//  Phase 6: Activity tracking for enhanced menu bar integration
//

import SwiftUI
import Foundation

// MARK: - Activity Models

struct ActivityItem: Identifiable, Codable {
    let id: UUID
    let operation: APIClient.TextOperation
    let originalText: String
    let processedText: String
    let applicationName: String
    let timestamp: Date
    let processingTime: TimeInterval
    let success: Bool
    
    init(
        id: UUID = UUID(),
        operation: APIClient.TextOperation,
        originalText: String,
        processedText: String,
        applicationName: String,
        timestamp: Date,
        processingTime: TimeInterval,
        success: Bool
    ) {
        self.id = id
        self.operation = operation
        self.originalText = originalText
        self.processedText = processedText
        self.applicationName = applicationName
        self.timestamp = timestamp
        self.processingTime = processingTime
        self.success = success
    }
    
    var formattedTimestamp: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    var shortOriginalText: String {
        if originalText.count <= 30 {
            return originalText
        }
        return String(originalText.prefix(27)) + "..."
    }
    
    var shortProcessedText: String {
        if processedText.count <= 30 {
            return processedText
        }
        return String(processedText.prefix(27)) + "..."
    }
}

enum ActivityFilter: String, CaseIterable {
    case all = "All"
    case today = "Today"
    case thisWeek = "This Week"
    case lastHour = "Last Hour"
    
    var timeInterval: TimeInterval? {
        switch self {
        case .all: return nil
        case .today: return 24 * 60 * 60
        case .thisWeek: return 7 * 24 * 60 * 60
        case .lastHour: return 60 * 60
        }
    }
}

// MARK: - Activity Tracker

class ActivityTracker: ObservableObject {
    @Published var recentActivities: [ActivityItem] = []
    @Published var totalOperations: Int = 0
    @Published var successRate: Double = 0.0
    @Published var averageProcessingTime: TimeInterval = 0.0
    
    private let maxStoredActivities = 100
    private let userDefaults = UserDefaults.standard
    private let activitiesKey = "QuillQuipRecentActivities"
    private let statsKey = "QuillQuipActivityStats"
    
    static let shared = ActivityTracker()
    
    private init() {
        loadActivities()
        setupNotificationObservers()
        updateStatistics()
    }
    
    // MARK: - Activity Management
    
    func addActivity(
        operation: APIClient.TextOperation,
        originalText: String,
        processedText: String,
        applicationName: String = "Unknown App",
        processingTime: TimeInterval,
        success: Bool
    ) {
        let activity = ActivityItem(
            operation: operation,
            originalText: originalText,
            processedText: processedText,
            applicationName: applicationName,
            timestamp: Date(),
            processingTime: processingTime,
            success: success
        )
        
        DispatchQueue.main.async {
            self.recentActivities.insert(activity, at: 0)
            
            // Keep only the most recent activities
            if self.recentActivities.count > self.maxStoredActivities {
                self.recentActivities = Array(self.recentActivities.prefix(self.maxStoredActivities))
            }
            
            self.updateStatistics()
            self.saveActivities()
        }
        
        print("📊 Activity tracked: \(operation.displayName) in \(applicationName) (\(success ? "✅" : "❌"))")
    }
    
    func clearActivities() {
        recentActivities.removeAll()
        updateStatistics()
        saveActivities()
    }
    
    func getFilteredActivities(filter: ActivityFilter) -> [ActivityItem] {
        guard let timeInterval = filter.timeInterval else {
            return recentActivities
        }
        
        let cutoffDate = Date().addingTimeInterval(-timeInterval)
        return recentActivities.filter { $0.timestamp >= cutoffDate }
    }
    
    // MARK: - Statistics
    
    private func updateStatistics() {
        totalOperations = recentActivities.count
        
        if !recentActivities.isEmpty {
            let successfulOps = recentActivities.filter { $0.success }.count
            successRate = Double(successfulOps) / Double(totalOperations)
            
            let totalTime = recentActivities.reduce(0) { $0 + $1.processingTime }
            averageProcessingTime = totalTime / Double(totalOperations)
        } else {
            successRate = 0.0
            averageProcessingTime = 0.0
        }
    }
    
    func getStatistics(for filter: ActivityFilter) -> ActivityStatistics {
        let activities = getFilteredActivities(filter: filter)
        let total = activities.count
        
        guard total > 0 else {
            return ActivityStatistics(
                totalOperations: 0,
                successRate: 0.0,
                averageProcessingTime: 0.0,
                operationBreakdown: [:],
                applicationBreakdown: [:]
            )
        }
        
        let successful = activities.filter { $0.success }.count
        let successRate = Double(successful) / Double(total)
        
        let totalTime = activities.reduce(0) { $0 + $1.processingTime }
        let avgTime = totalTime / Double(total)
        
        // Operation breakdown
        var operationCounts: [APIClient.TextOperation: Int] = [:]
        for activity in activities {
            operationCounts[activity.operation, default: 0] += 1
        }
        
        // Application breakdown
        var appCounts: [String: Int] = [:]
        for activity in activities {
            appCounts[activity.applicationName, default: 0] += 1
        }
        
        return ActivityStatistics(
            totalOperations: total,
            successRate: successRate,
            averageProcessingTime: avgTime,
            operationBreakdown: operationCounts,
            applicationBreakdown: appCounts
        )
    }
    
    // MARK: - Persistence
    
    private func saveActivities() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(recentActivities)
            userDefaults.set(data, forKey: activitiesKey)
        } catch {
            print("❌ Failed to save activities: \(error)")
        }
    }
    
    private func loadActivities() {
        guard let data = userDefaults.data(forKey: activitiesKey) else { return }
        
        do {
            let decoder = JSONDecoder()
            recentActivities = try decoder.decode([ActivityItem].self, from: data)
            print("✅ Loaded \(recentActivities.count) activities")
        } catch {
            print("❌ Failed to load activities: \(error)")
            recentActivities = []
        }
    }
    
    // MARK: - Notification Observers
    
    private func setupNotificationObservers() {
        // Listen for text processing events
        NotificationCenter.default.addObserver(
            forName: .textReplacementSuccess,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleTextReplacementSuccess(notification)
        }
        
        NotificationCenter.default.addObserver(
            forName: .textReplacementFailed,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleTextReplacementFailed(notification)
        }
    }
    
    private func handleTextReplacementSuccess(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let originalText = userInfo["originalText"] as? String,
              let processedText = userInfo["processedText"] as? String,
              let operationString = userInfo["operation"] as? String,
              let operation = APIClient.TextOperation(rawValue: operationString) else {
            return
        }
        
        // Try to get application name from detector
        let appName = ApplicationDetector.shared.getCurrentApplicationName() ?? "Unknown App"
        
        addActivity(
            operation: operation,
            originalText: originalText,
            processedText: processedText,
            applicationName: appName,
            processingTime: 0.0, // We don't have processing time in this context
            success: true
        )
    }
    
    private func handleTextReplacementFailed(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let originalText = userInfo["originalText"] as? String,
              let processedText = userInfo["processedText"] as? String,
              let operationString = userInfo["operation"] as? String,
              let operation = APIClient.TextOperation(rawValue: operationString) else {
            return
        }
        
        let appName = ApplicationDetector.shared.getCurrentApplicationName() ?? "Unknown App"
        
        addActivity(
            operation: operation,
            originalText: originalText,
            processedText: processedText,
            applicationName: appName,
            processingTime: 0.0,
            success: false
        )
    }
    
    func getDebugInfo() -> [String: Any] {
        [
            "totalOperations": totalOperations,
            "successRate": successRate,
            "averageProcessingTime": averageProcessingTime,
            "recentActivityCount": recentActivities.count,
            "maxStoredActivities": maxStoredActivities
        ]
    }
}

// MARK: - Statistics Model

struct ActivityStatistics {
    let totalOperations: Int
    let successRate: Double
    let averageProcessingTime: TimeInterval
    let operationBreakdown: [APIClient.TextOperation: Int]
    let applicationBreakdown: [String: Int]
    
    var formattedSuccessRate: String {
        return String(format: "%.1f%%", successRate * 100)
    }
    
    var formattedAverageTime: String {
        return String(format: "%.1fs", averageProcessingTime)
    }
}

// MARK: - Application Detector Extension

extension ApplicationDetector {
    static let shared = ApplicationDetector()
    
    func getCurrentApplicationName() -> String? {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        
        return frontmostApp.localizedName
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let activityAdded = Notification.Name("QuillQuipActivityAdded")
    static let activitiesCleared = Notification.Name("QuillQuipActivitiesCleared")
}
