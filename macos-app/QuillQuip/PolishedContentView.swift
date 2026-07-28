//
//  PolishedContentView.swift
//  QuillQuip
//
//  Phase 6: Enhanced main content view with polish and animations
//

import SwiftUI

struct PolishedContentView: View {
    @EnvironmentObject var accessibilityManager: AccessibilityManager
    @EnvironmentObject var textMonitor: TextSelectionMonitor
    @EnvironmentObject var apiClient: APIClient
    @EnvironmentObject var tooltipManager: TooltipManager
    @EnvironmentObject var settings: QuillQuipSettings
    @EnvironmentObject var windowManager: QuillQuipWindowManager
    @EnvironmentObject var activityTracker: ActivityTracker
    @EnvironmentObject var performanceMonitor: PerformanceMonitor
    @EnvironmentObject var errorManager: ErrorManager
    
    @State private var isBackendHealthy = false
    @State private var backendStatus = "Checking..."
    @State private var selectedText = "No text selected"
    @State private var lastProcessedResult = ""
    @State private var showingTestResult = false
    @State private var testOperation: APIClient.TextOperation = .refine
    @State private var animatedElements = false
    @State private var currentTab: ContentTab = .overview
    
    enum ContentTab: String, CaseIterable {
        case overview = "Overview"
        case activity = "Activity"
        case performance = "Performance"
        case settings = "Settings"
        
        var icon: String {
            switch self {
            case .overview: return "house.fill"
            case .activity: return "chart.bar.fill"
            case .performance: return "speedometer"
            case .settings: return "gear"
            }
        }
    }
    
    var body: some View {
        NavigationView {
            // Sidebar navigation
            VStack(alignment: .leading, spacing: 8) {
                // App header
                headerSection
                
                Divider()
                    .padding(.horizontal)
                
                // Navigation tabs
                navigationSection
                
                Spacer()
                
                // Quick actions
                quickActionsSection
            }
            .frame(width: 160)
            .background(sidebarBackground)
            
            // Main content area
            mainContentArea
                .frame(minWidth: 290)
        }
        .onAppear {
            setupContentView()
            startAppearanceAnimation()
        }
        .onReceive(NotificationCenter.default.publisher(for: .textSelected)) { notification in
            if let text = notification.userInfo?["text"] as? String {
                withAnimation(AnimationConfig.smooth) {
                    selectedText = text
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .quillQuipErrorOccurred)) { _ in
            // Visual feedback for errors
            withAnimation(AnimationConfig.bouncy) {
                // Could add error indicator here
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                // Animated app icon
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        LinearGradient(
                            colors: [.blue, .blue.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)
                    .overlay(
                        Text("🦙")
                            .font(.title3)
                    )
                    .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                    .scaleEffect(animatedElements ? 1.0 : 0.8)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("QuillQuip")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .opacity(animatedElements ? 1.0 : 0.0)
                    
                    HStack(spacing: 4) {
                        AnimatedStatusIndicator(
                            status: overallStatus,
                            size: 12
                        )
                        
                        Text(overallStatusText)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .opacity(animatedElements ? 1.0 : 0.0)
                }
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 16)
        }
    }
    
    // MARK: - Navigation Section
    
    private var navigationSection: some View {
        VStack(spacing: 4) {
            ForEach(ContentTab.allCases, id: \.self) { tab in
                NavigationTabButton(
                    tab: tab,
                    isSelected: currentTab == tab,
                    isAnimated: animatedElements
                ) {
                    selectTab(tab)
                }
            }
        }
        .padding(.horizontal, 8)
    }
    
    // MARK: - Quick Actions Section
    
    private var quickActionsSection: some View {
        VStack(spacing: 8) {
            Divider()
                .padding(.horizontal)
            
            VStack(spacing: 6) {
                PolishedQuickActionButton(
                    icon: "gear",
                    title: "Preferences",
                    isAnimated: animatedElements
                ) {
                    windowManager.showPreferences()
                }
                
                PolishedQuickActionButton(
                    icon: "info.circle",
                    title: "About",
                    isAnimated: animatedElements
                ) {
                    windowManager.showAboutWindow()
                }
                
                if settings.enableDebugMode {
                    PolishedQuickActionButton(
                        icon: "wrench.and.screwdriver",
                        title: "Debug",
                        isAnimated: animatedElements
                    ) {
                        showDebugInfo()
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Main Content Area
    
    private var mainContentArea: some View {
        Group {
            switch currentTab {
            case .overview:
                OverviewContentView()
            case .activity:
                ActivityContentView()
            case .performance:
                PerformanceContentView()
            case .settings:
                QuickSettingsContentView()
            }
        }
        .transition(.asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        ))
        .environmentObject(accessibilityManager)
        .environmentObject(textMonitor)
        .environmentObject(apiClient)
        .environmentObject(tooltipManager)
        .environmentObject(settings)
        .environmentObject(activityTracker)
        .environmentObject(performanceMonitor)
        .environmentObject(errorManager)
    }
    
    // MARK: - Background Views
    
    private var sidebarBackground: some View {
        VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow)
            .overlay(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.03)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
    }
    
    // MARK: - Computed Properties
    
    private var overallStatus: AnimatedStatusIndicator.StatusType {
        if !settings.isEnabled {
            return .disconnected
        } else if apiClient.isProcessing {
            return .processing
        } else if !accessibilityManager.hasPermissions {
            return .error
        } else if !isBackendHealthy {
            return .warning
        } else {
            return .connected
        }
    }
    
    private var overallStatusText: String {
        if !settings.isEnabled {
            return "Disabled"
        } else if apiClient.isProcessing {
            return "Processing"
        } else if !accessibilityManager.hasPermissions {
            return "Needs permissions"
        } else if !isBackendHealthy {
            return "Backend offline"
        } else {
            return "Ready"
        }
    }
    
    // MARK: - Animation Methods
    
    private func startAppearanceAnimation() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) {
            animatedElements = true
        }
    }
    
    private func selectTab(_ tab: ContentTab) {
        guard tab != currentTab else { return }
        
        withAnimation(AnimationConfig.smooth) {
            currentTab = tab
        }
        
        HapticFeedback.shared.selection()
    }
    
    // MARK: - Setup Methods
    
    private func setupContentView() {
        Task {
            await checkBackendHealth()
        }
        
        // Setup monitoring if enabled
        if settings.enablePerformanceMonitoring && !performanceMonitor.isMonitoring {
            performanceMonitor.startMonitoring()
        }
    }
    
    private func checkBackendHealth() async {
        backendStatus = "Checking..."
        isBackendHealthy = await apiClient.checkHealth()
        
        await MainActor.run {
            if isBackendHealthy {
                backendStatus = "Connected"
            } else {
                backendStatus = "Offline"
            }
        }
    }
    
    private func showDebugInfo() {
        let debugInfo = [
            "Window Manager": windowManager.getWindowInfo(),
            "Activity Tracker": activityTracker.getDebugInfo(),
            "Performance Monitor": performanceMonitor.getDebugInfo(),
            "Settings": settings.getDebugInfo()
        ]
        
        print("🐛 QuillQuip Debug Info:")
        for (section, info) in debugInfo {
            print("  \(section): \(info)")
        }
        
        // Could show debug window here
    }
}

// MARK: - Navigation Tab Button

struct NavigationTabButton: View {
    let tab: PolishedContentView.ContentTab
    let isSelected: Bool
    let isAnimated: Bool
    let action: () -> Void
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: tab.icon)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 16)
                    .foregroundColor(iconColor)
                
                Text(tab.rawValue)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(textColor)
                
                Spacer()
                
                if isSelected {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(.blue)
                        .frame(width: 2, height: 16)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(backgroundColor)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AnimationConfig.snappy) {
                isHovered = hovering
            }
        }
        .scaleEffect(isAnimated ? 1.0 : 0.8)
        .opacity(isAnimated ? 1.0 : 0.0)
        .animation(AnimationConfig.smooth.delay(Double(PolishedContentView.ContentTab.allCases.firstIndex(of: tab) ?? 0) * 0.1), value: isAnimated)
    }
    
    private var iconColor: Color {
        if isSelected {
            return .blue
        } else if isHovered {
            return .primary
        } else {
            return .secondary
        }
    }
    
    private var textColor: Color {
        if isSelected {
            return .primary
        } else if isHovered {
            return .primary
        } else {
            return .secondary
        }
    }
    
    private var backgroundColor: Color {
        if isSelected {
            return .blue.opacity(0.1)
        } else if isHovered {
            return .gray.opacity(0.1)
        } else {
            return .clear
        }
    }
}

// MARK: - Quick Action Button

struct PolishedQuickActionButton: View {
    let icon: String
    let title: String
    let isAnimated: Bool
    let action: () -> Void
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .frame(width: 14)
                
                Text(title)
                    .font(.caption)
            }
            .foregroundColor(isHovered ? .blue : .secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isHovered ? .blue.opacity(0.1) : .clear)
            .cornerRadius(4)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AnimationConfig.snappy) {
                isHovered = hovering
            }
        }
        .scaleEffect(isAnimated ? 1.0 : 0.8)
        .opacity(isAnimated ? 1.0 : 0.0)
    }
}

// MARK: - Content Views (Placeholder implementations)

struct OverviewContentView: View {
    @EnvironmentObject var accessibilityManager: AccessibilityManager
    @EnvironmentObject var apiClient: APIClient
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("QuillQuip Overview")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)
                
                // System status cards
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                    StatusCard(
                        title: "Accessibility",
                        status: accessibilityManager.hasPermissions ? "Enabled" : "Required",
                        icon: "accessibility",
                        isGood: accessibilityManager.hasPermissions
                    )
                    
                    StatusCard(
                        title: "Backend",
                        status: apiClient.isConnected ? "Connected" : "Offline",
                        icon: "server.rack",
                        isGood: apiClient.isConnected
                    )
                    
                    StatusCard(
                        title: "QuillQuip",
                        status: settings.isEnabled ? "Enabled" : "Disabled",
                        icon: "power.circle",
                        isGood: settings.isEnabled
                    )
                    
                    StatusCard(
                        title: "Monitoring",
                        status: "Active",
                        icon: "eye.circle",
                        isGood: true
                    )
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }
}

struct ActivityContentView: View {
    @EnvironmentObject var activityTracker: ActivityTracker
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Recent Activity")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)
                
                if activityTracker.recentActivities.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.badge.questionmark")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        
                        Text("No recent activity")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Text("Start using QuillQuip to see your activity here")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(activityTracker.recentActivities.prefix(10)) { activity in
                            ActivityItemRow(activity: activity)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
    }
}

struct PerformanceContentView: View {
    @EnvironmentObject var performanceMonitor: PerformanceMonitor
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Performance")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)
                
                if let metrics = performanceMonitor.currentMetrics {
                    VStack(spacing: 16) {
                        PerformanceMetricCard(
                            title: "Memory Usage",
                            value: "\(String(format: "%.1f", metrics.memoryUsage.appMemoryMB)) MB",
                            icon: "memorychip"
                        )
                        
                        PerformanceMetricCard(
                            title: "API Response Time",
                            value: metrics.apiMetrics.formattedAvgResponseTime,
                            icon: "timer"
                        )
                        
                        PerformanceMetricCard(
                            title: "Success Rate",
                            value: metrics.apiMetrics.formattedSuccessRate,
                            icon: "checkmark.circle"
                        )
                    }
                    .padding(.horizontal)
                } else {
                    Text("Performance monitoring disabled")
                        .foregroundColor(.secondary)
                        .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
    }
}

struct QuickSettingsContentView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Quick Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)
                
                VStack(spacing: 12) {
                    QuickToggle("Enable QuillQuip", isOn: $settings.isEnabled)
                    QuickToggle("Start at Login", isOn: $settings.startAtLogin)
                    QuickToggle("Show Tooltips", isOn: $settings.showTooltipAutomatically)
                    QuickToggle("Performance Monitoring", isOn: $settings.enablePerformanceMonitoring)
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }
}

// MARK: - Helper Views

struct StatusCard: View {
    let title: String
    let status: String
    let icon: String
    let isGood: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(isGood ? .green : .red)
                Spacer()
                Image(systemName: isGood ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(isGood ? .green : .red)
                    .font(.caption)
            }
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(status)
                .font(.headline)
                .fontWeight(.semibold)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct ActivityItemRow: View {
    let activity: ActivityItem
    
    var body: some View {
        HStack {
            Image(systemName: activity.operation.systemImage)
                .foregroundColor(activity.success ? .blue : .red)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("\(activity.operation.displayName) in \(activity.applicationName)")
                    .font(.caption)
                
                Text(activity.shortOriginalText)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(activity.formattedTimestamp)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.gray.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
    }
}

struct PerformanceMetricCard: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            
            Spacer()
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct QuickToggle: View {
    let title: String
    @Binding var isOn: Bool
    
    init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }
    
    var body: some View {
        HStack {
            Text(title)
                .font(.caption)
            
            Spacer()
            
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .scaleEffect(0.8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
    }
}
