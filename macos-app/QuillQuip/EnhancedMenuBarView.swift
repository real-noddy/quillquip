//
//  EnhancedMenuBarView.swift
//  QuillQuip
//
//  Phase 6: Enhanced menu bar with activity tracking, better status indicators, and context menu
//

import SwiftUI

struct EnhancedMenuBarView: View {
    @EnvironmentObject var accessibilityManager: AccessibilityManager
    @EnvironmentObject var textMonitor: TextSelectionMonitor
    @EnvironmentObject var apiClient: APIClient
    @EnvironmentObject var tooltipManager: TooltipManager
    @EnvironmentObject var settings: QuillQuipSettings
    @StateObject private var activityTracker = ActivityTracker.shared
    
    @State private var showingPreferences = false
    @State private var showingAbout = false
    @State private var isBackendHealthy = false
    @State private var connectionLatency: TimeInterval?
    @State private var showingActivityDetails = false
    @State private var selectedActivityFilter: ActivityFilter = .today
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with QuillQuip branding
            VStack(spacing: 8) {
                headerSection
                statusIndicators
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            
            Divider()
                .padding(.horizontal, 8)
            
            // Recent Activity Section
            if !activityTracker.recentActivities.isEmpty {
                recentActivitySection
                
                Divider()
                    .padding(.horizontal, 8)
            }
            
            // Quick Actions
            quickActionsSection
            
            Divider()
                .padding(.horizontal, 8)
            
            // Settings and About
            settingsSection
        }
        .frame(width: 280)
        .onAppear {
            Task {
                await checkBackendHealth()
            }
        }
        .sheet(isPresented: $showingPreferences) {
            PreferencesWindow()
                .environmentObject(accessibilityManager)
                .environmentObject(textMonitor)
                .environmentObject(apiClient)
                .environmentObject(tooltipManager)
                .environmentObject(settings)
        }
        .sheet(isPresented: $showingAbout) {
            AboutWindow()
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        HStack {
            Image(systemName: statusIcon)
                .font(.title2)
                .foregroundColor(statusColor)
                .symbolRenderingMode(.multicolor)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("QuillQuip")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(statusText)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Master toggle
            if settings.isEnabled {
                Button(action: toggleQuillQuip) {
                    Image(systemName: settings.isEnabled ? "power.circle.fill" : "power.circle")
                        .font(.title3)
                        .foregroundColor(settings.isEnabled ? .green : .secondary)
                }
                .buttonStyle(.plain)
                .help(settings.isEnabled ? "Disable QuillQuip" : "Enable QuillQuip")
            }
        }
    }
    
    // MARK: - Status Indicators
    
    private var statusIndicators: some View {
        VStack(spacing: 6) {
            StatusIndicatorRow(
                icon: "accessibility",
                title: "Accessibility",
                status: accessibilityManager.hasPermissions ? "Enabled" : "Required",
                isGood: accessibilityManager.hasPermissions,
                action: accessibilityManager.hasPermissions ? nil : {
                    accessibilityManager.requestPermissions()
                }
            )
            
            StatusIndicatorRow(
                icon: "eye.circle",
                title: "Monitoring",
                status: textMonitor.isMonitoring ? "Active" : "Paused",
                isGood: textMonitor.isMonitoring,
                action: textMonitor.isMonitoring ? nil : {
                    textMonitor.startMonitoring()
                }
            )
            
            StatusIndicatorRow(
                icon: "network",
                title: "Backend",
                status: backendStatusText,
                isGood: isBackendHealthy,
                action: isBackendHealthy ? nil : {
                    Task { await checkBackendHealth() }
                }
            )
        }
    }
    
    // MARK: - Recent Activity Section
    
    private var recentActivitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent Activity")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Spacer()
                
                Button("View All") {
                    showingActivityDetails = true
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.blue)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            
            VStack(spacing: 4) {
                ForEach(Array(activityTracker.recentActivities.prefix(3))) { activity in
                    ActivityRow(activity: activity)
                }
            }
            .padding(.horizontal, 8)
        }
        .sheet(isPresented: $showingActivityDetails) {
            ActivityDetailsWindow()
                .environmentObject(activityTracker)
        }
    }
    
    // MARK: - Quick Actions Section
    
    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Quick Actions")
                .font(.subheadline)
                .fontWeight(.medium)
                .padding(.horizontal, 12)
                .padding(.top, 8)
            
            VStack(spacing: 2) {
                if !accessibilityManager.hasPermissions {
                    QuickActionButton(
                        icon: "accessibility",
                        title: "Enable Accessibility",
                        subtitle: "Required for text detection"
                    ) {
                        accessibilityManager.requestPermissions()
                    }
                }
                
                QuickActionButton(
                    icon: isBackendHealthy ? "checkmark.circle" : "exclamationmark.triangle",
                    title: "Check Backend",
                    subtitle: isBackendHealthy ? "Backend is running" : "Test connection"
                ) {
                    Task { await checkBackendHealth() }
                }
                
                QuickActionButton(
                    icon: "wand.and.rays",
                    title: "Test Tooltip",
                    subtitle: "Show sample tooltip"
                ) {
                    tooltipManager.forceShowTooltip()
                }
                .disabled(!isBackendHealthy || !accessibilityManager.hasPermissions)
                
                if settings.enableDebugMode {
                    QuickActionButton(
                        icon: "wrench.and.screwdriver",
                        title: "Debug Info",
                        subtitle: "Show diagnostic information"
                    ) {
                        showDebugInfo()
                    }
                }
            }
            .padding(.horizontal, 8)
        }
    }
    
    // MARK: - Settings Section
    
    private var settingsSection: some View {
        VStack(spacing: 2) {
            QuickActionButton(
                icon: "gear",
                title: "Preferences...",
                subtitle: "Configure QuillQuip settings"
            ) {
                showingPreferences = true
                NSApp.activate(ignoringOtherApps: true)
            }
            
            QuickActionButton(
                icon: "info.circle",
                title: "About QuillQuip",
                subtitle: "Version and credits"
            ) {
                showingAbout = true
            }
            
            QuickActionButton(
                icon: "power",
                title: "Quit QuillQuip",
                subtitle: "Exit the application"
            ) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }
    
    // MARK: - Computed Properties
    
    private var statusIcon: String {
        if !settings.isEnabled {
            return "power.circle"
        } else if apiClient.isProcessing {
            return "gearshape.2.fill"
        } else if !accessibilityManager.hasPermissions {
            return "exclamationmark.triangle.fill"
        } else if !isBackendHealthy {
            return "wifi.exclamationmark"
        } else {
            return "pencil.circle.fill"
        }
    }
    
    private var statusColor: Color {
        if !settings.isEnabled {
            return .secondary
        } else if apiClient.isProcessing {
            return .orange
        } else if !accessibilityManager.hasPermissions || !isBackendHealthy {
            return .red
        } else {
            return .blue
        }
    }
    
    private var statusText: String {
        if !settings.isEnabled {
            return "Disabled"
        } else if apiClient.isProcessing {
            return "Processing text..."
        } else if !accessibilityManager.hasPermissions {
            return "Accessibility required"
        } else if !isBackendHealthy {
            return "Backend offline"
        } else {
            return "Ready"
        }
    }
    
    private var backendStatusText: String {
        if isBackendHealthy {
            if let latency = connectionLatency {
                return "Connected (\(Int(latency * 1000))ms)"
            } else {
                return "Connected"
            }
        } else {
            return "Offline"
        }
    }
    
    // MARK: - Actions
    
    private func toggleQuillQuip() {
        settings.isEnabled.toggle()
        
        if settings.isEnabled {
            if accessibilityManager.hasPermissions {
                textMonitor.startMonitoring()
            }
        } else {
            textMonitor.stopMonitoring()
            tooltipManager.hideTooltip()
        }
    }
    
    private func checkBackendHealth() async {
        isBackendHealthy = await apiClient.checkHealth()
        connectionLatency = apiClient.connectionLatency
    }
    
    private func showDebugInfo() {
        // Show debug information in a window or sheet
        let debugInfo = [
            "Accessibility": accessibilityManager.getSystemInfo(),
            "API Client": apiClient.getConnectionInfo(),
            "Tooltip Manager": tooltipManager.getDebugInfo(),
            "Settings": settings.getDebugInfo()
        ]
        
        // For now, just print to console
        print("🐛 QuillQuip Debug Info:")
        for (section, info) in debugInfo {
            print("  \(section): \(info)")
        }
    }
}

// MARK: - Supporting Views

struct StatusIndicatorRow: View {
    let icon: String
    let title: String
    let status: String
    let isGood: Bool
    let action: (() -> Void)?
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.caption)
                .frame(width: 16)
                .foregroundColor(.secondary)
            
            Text(title)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Text(status)
                .font(.caption)
                .foregroundColor(isGood ? .green : .orange)
            
            if let action = action {
                Button("Fix") {
                    action()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.blue)
            }
        }
    }
}

struct ActivityRow: View {
    let activity: ActivityItem
    
    var body: some View {
        HStack {
            Image(systemName: activity.operation.systemImage)
                .font(.caption)
                .frame(width: 16)
                .foregroundColor(activity.success ? .blue : .red)
            
            VStack(alignment: .leading, spacing: 1) {
                Text("\(activity.operation.displayName) in \(activity.applicationName)")
                    .font(.caption)
                    .lineLimit(1)
                
                Text(activity.shortOriginalText)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            Text(activity.formattedTimestamp)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.gray.opacity(0.05))
        .cornerRadius(4)
    }
}

struct QuickActionButton: View {
    let icon: String
    let title: String
    let subtitle: String
    let action: () -> Void
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .frame(width: 20)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13))
                        .fontWeight(.medium)
                    
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isHovered {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isHovered ? .blue.opacity(0.1) : .clear)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Activity Details Window

struct ActivityDetailsWindow: View {
    @EnvironmentObject var activityTracker: ActivityTracker
    @State private var selectedFilter: ActivityFilter = .today
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Text("QuillQuip Activity")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("Done") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
            
            // Filter picker
            Picker("Filter", selection: $selectedFilter) {
                ForEach(ActivityFilter.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            
            // Statistics
            let stats = activityTracker.getStatistics(for: selectedFilter)
            
            if stats.totalOperations > 0 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Statistics")
                        .font(.headline)
                    
                    HStack {
                        StatCard(title: "Total Operations", value: "\(stats.totalOperations)")
                        StatCard(title: "Success Rate", value: stats.formattedSuccessRate)
                        StatCard(title: "Avg Time", value: stats.formattedAverageTime)
                    }
                }
            }
            
            // Activity list
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(activityTracker.getFilteredActivities(filter: selectedFilter)) { activity in
                        DetailedActivityRow(activity: activity)
                    }
                }
            }
            
            Spacer()
        }
        .padding()
        .frame(width: 600, height: 500)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.gray.opacity(0.1))
        .cornerRadius(8)
    }
}

struct DetailedActivityRow: View {
    let activity: ActivityItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: activity.operation.systemImage)
                    .foregroundColor(activity.success ? .blue : .red)
                
                Text(activity.operation.displayName)
                    .fontWeight(.medium)
                
                Text("in \(activity.applicationName)")
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text(activity.formattedTimestamp)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Original:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(activity.originalText)
                    .font(.caption)
                    .padding(4)
                    .background(.gray.opacity(0.1))
                    .cornerRadius(4)
                
                Text("Result:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(activity.processedText)
                    .font(.caption)
                    .padding(4)
                    .background(activity.success ? .blue.opacity(0.1) : .red.opacity(0.1))
                    .cornerRadius(4)
            }
        }
        .padding()
        .background(.regularMaterial)
        .cornerRadius(8)
    }
}

// MARK: - About Window

struct AboutWindow: View {
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "pencil.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.blue)
            
            VStack(spacing: 8) {
                Text("QuillQuip")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("AI-Powered Writing Assistant")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("• Private, local AI processing")
                Text("• Works across all macOS applications")
                Text("• Four intelligent text operations")
                Text("• System-wide accessibility integration")
            }
            .font(.caption)
            
            Button("Done") {
                presentationMode.wrappedValue.dismiss()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(30)
        .frame(width: 300)
    }
}
