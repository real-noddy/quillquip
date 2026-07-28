//
//  PreferencesWindow.swift
//  QuillQuip
//
//  Phase 6: Comprehensive preferences window with multiple tabs
//

import SwiftUI

struct PreferencesWindow: View {
    @StateObject private var settings = QuillQuipSettings.shared
    @Environment(\.presentationMode) var presentationMode
    
    @State private var selectedTab: PreferencesTab = .general
    @State private var showingResetAlert = false
    @State private var showingImportPicker = false
    @State private var showingExportPicker = false
    @State private var alertMessage = ""
    @State private var showingAlert = false
    
    enum PreferencesTab: String, CaseIterable {
        case general = "General"
        case aiSettings = "AI Settings"
        case appearance = "Appearance"
        case shortcuts = "Shortcuts"
        case advanced = "Advanced"
        
        var icon: String {
            switch self {
            case .general: return "gear"
            case .aiSettings: return "brain"
            case .appearance: return "paintbrush"
            case .shortcuts: return "keyboard"
            case .advanced: return "wrench.and.screwdriver"
            }
        }
    }
    
    var body: some View {
        HSplitView {
            // Sidebar
            VStack(alignment: .leading, spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "pencil.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("QuillQuip")
                                .font(.headline)
                                .fontWeight(.semibold)
                            Text("Preferences")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top)
                }
                
                Divider()
                    .padding(.horizontal)
                
                // Tab Navigation
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(PreferencesTab.allCases, id: \.self) { tab in
                        PreferencesTabButton(
                            tab: tab,
                            isSelected: selectedTab == tab
                        ) {
                            selectedTab = tab
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                
                Spacer()
                
                // Footer with settings actions
                VStack(spacing: 8) {
                    Divider()
                    
                    HStack(spacing: 8) {
                        Button("Reset") {
                            showingResetAlert = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        
                        Button("Export") {
                            exportSettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        
                        Button("Import") {
                            showingImportPicker = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .font(.caption)
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .frame(width: 160)
            .background(.regularMaterial)
            
            // Content Area
            VStack(alignment: .leading, spacing: 0) {
                // Tab Content
                Group {
                    switch selectedTab {
                    case .general:
                        GeneralPreferencesView()
                    case .aiSettings:
                        AISettingsPreferencesView()
                    case .appearance:
                        AppearancePreferencesView()
                    case .shortcuts:
                        ShortcutsPreferencesView()
                    case .advanced:
                        AdvancedPreferencesView()
                    }
                }
                .environmentObject(settings)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                
                Divider()
                
                // Bottom buttons
                HStack {
                    Spacer()
                    
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }
                .padding()
            }
        }
        .frame(width: 700, height: 500)
        .alert("Reset Settings", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                settings.resetToDefaults()
            }
        } message: {
            Text("This will reset all QuillQuip settings to their default values. This action cannot be undone.")
        }
        .alert("QuillQuip", isPresented: $showingAlert) {
            Button("OK") { }
        } message: {
            Text(alertMessage)
        }
        .fileImporter(
            isPresented: $showingImportPicker,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            importSettings(result: result)
        }
    }
    
    private func exportSettings() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "QuillQuip-Settings.json"
        panel.title = "Export QuillQuip Settings"
        
        panel.begin { response in
            if response == .OK, let url = panel.url {
                if let data = settings.exportSettings() {
                    do {
                        try data.write(to: url)
                        alertMessage = "Settings exported successfully!"
                        showingAlert = true
                    } catch {
                        alertMessage = "Failed to export settings: \(error.localizedDescription)"
                        showingAlert = true
                    }
                }
            }
        }
    }
    
    private func importSettings(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            
            do {
                let data = try Data(contentsOf: url)
                if settings.importSettings(from: data) {
                    alertMessage = "Settings imported successfully!"
                } else {
                    alertMessage = "Failed to import settings. Please check the file format."
                }
                showingAlert = true
            } catch {
                alertMessage = "Failed to read settings file: \(error.localizedDescription)"
                showingAlert = true
            }
            
        case .failure(let error):
            alertMessage = "Import cancelled: \(error.localizedDescription)"
            showingAlert = true
        }
    }
}

// MARK: - Tab Button

struct PreferencesTabButton: View {
    let tab: PreferencesWindow.PreferencesTab
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: tab.icon)
                    .font(.system(size: 14))
                    .frame(width: 16)
                
                Text(tab.rawValue)
                    .font(.system(size: 13))
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? .blue.opacity(0.2) : .clear)
            )
            .foregroundColor(isSelected ? .blue : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - General Preferences

struct GeneralPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PreferencesSection("QuillQuip Control") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Enable QuillQuip", isOn: $settings.isEnabled)
                            .help("Master switch to enable/disable QuillQuip functionality")
                        
                        Toggle("Start QuillQuip at login", isOn: $settings.startAtLogin)
                            .help("Automatically start QuillQuip when you log into your Mac")
                            .disabled(!settings.isEnabled)
                    }
                }
                
                PreferencesSection("Tooltip Behavior") {
                    VStack(alignment: .leading, spacing: 16) {
                        Toggle("Show tooltip automatically on text selection", isOn: $settings.showTooltipAutomatically)
                            .help("Automatically show tooltip when text is selected")
                            .disabled(!settings.isEnabled)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Tooltip delay:")
                                Spacer()
                                Text("\(settings.tooltipDelay, specifier: "%.1f")s")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            
                            Slider(value: $settings.tooltipDelay, in: 0.1...2.0, step: 0.1)
                                .disabled(!settings.isEnabled || !settings.showTooltipAutomatically)
                        }
                        .help("How long to wait before showing the tooltip")
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Auto-hide after:")
                                Spacer()
                                Picker("", selection: $settings.autoHideDelay) {
                                    ForEach(AutoHideDelay.allCases, id: \.self) { delay in
                                        Text(delay.displayName).tag(delay)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(width: 120)
                            }
                        }
                        .help("Automatically hide tooltip after this duration")
                        .disabled(!settings.isEnabled)
                    }
                }
                
                Spacer()
            }
            .padding()
        }
    }
}

// MARK: - AI Settings Preferences

struct AISettingsPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    @State private var isTestingConnection = false
    @State private var connectionTestResult: String?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PreferencesSection("API Configuration") {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("API Endpoint:")
                            TextField("http://127.0.0.1:8000", text: $settings.apiEndpoint)
                                .textFieldStyle(.roundedBorder)
                                .help("The URL where QuillQuip backend is running")
                        }
                        
                        HStack {
                            Button(isTestingConnection ? "Testing..." : "Test Connection") {
                                testConnection()
                            }
                            .disabled(isTestingConnection || settings.apiEndpoint.isEmpty)
                            
                            if let result = connectionTestResult {
                                Text(result)
                                    .font(.caption)
                                    .foregroundColor(result.contains("✅") ? .green : .red)
                            }
                        }
                    }
                }
                
                PreferencesSection("Request Settings") {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Request timeout:")
                                Spacer()
                                Text("\(Int(settings.requestTimeout))s")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            
                            Slider(value: $settings.requestTimeout, in: 10...60, step: 5)
                        }
                        .help("Maximum time to wait for API responses")
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Max text length:")
                            HStack {
                                TextField("5000", value: $settings.maxTextLength, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 100)
                                Text("characters")
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                        }
                        .help("Maximum number of characters to process at once")
                    }
                }
                
                PreferencesSection("Caching") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Enable request caching", isOn: $settings.enableCaching)
                            .help("Cache API responses to improve performance and reduce duplicate requests")
                        
                        HStack {
                            Text("Cache duration:")
                            Spacer()
                            Picker("", selection: $settings.cacheDuration) {
                                ForEach(CacheDuration.allCases, id: \.self) { duration in
                                    Text(duration.displayName).tag(duration)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(width: 100)
                        }
                        .disabled(!settings.enableCaching)
                        .help("How long to keep cached responses")
                    }
                }
                
                Spacer()
            }
            .padding()
        }
    }
    
    private func testConnection() {
        isTestingConnection = true
        connectionTestResult = nil
        
        Task {
            let client = APIClient.shared
            let result = await client.testConnection()
            
            await MainActor.run {
                isTestingConnection = false
                if result.success {
                    connectionTestResult = "✅ Connected (\(Int((result.latency ?? 0) * 1000))ms)"
                } else {
                    connectionTestResult = "❌ Failed: \(result.error ?? "Unknown error")"
                }
                
                // Clear result after 5 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    connectionTestResult = nil
                }
            }
        }
    }
}

// MARK: - Appearance Preferences

struct AppearancePreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PreferencesSection("Tooltip Positioning") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Tooltip position:", selection: $settings.tooltipPosition) {
                            ForEach(TooltipPosition.allCases, id: \.self) { position in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(position.displayName)
                                    Text(position.description)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .tag(position)
                            }
                        }
                        .pickerStyle(.radioGroup)
                        .help("How to position the tooltip relative to selected text")
                    }
                }
                
                PreferencesSection("Visual Style") {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Theme:")
                            Spacer()
                            Picker("", selection: $settings.theme) {
                                ForEach(AppTheme.allCases, id: \.self) { theme in
                                    Text(theme.displayName).tag(theme)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 180)
                        }
                        .help("Choose the appearance theme for QuillQuip")
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Blur intensity:")
                                Spacer()
                                Text("\(Int(settings.blurIntensity * 100))%")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            
                            Slider(value: $settings.blurIntensity, in: 0...1, step: 0.1)
                        }
                        .help("Adjust the background blur effect intensity")
                        
                        HStack {
                            Text("Button style:")
                            Spacer()
                            Picker("", selection: $settings.buttonStyle) {
                                ForEach(AppButtonStyle.allCases, id: \.self) { style in
                                    Text(style.displayName).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 180)
                        }
                        .help("Choose the visual style for tooltip buttons")
                    }
                }
                
                PreferencesSection("Interface Options") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Show keyboard shortcuts in tooltip", isOn: $settings.showKeyboardShortcuts)
                            .help("Display keyboard shortcuts on tooltip buttons")
                    }
                }
                
                Spacer()
            }
            .padding()
        }
    }
}

// MARK: - Shortcuts Preferences

struct ShortcutsPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PreferencesSection("Global Shortcuts") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Show tooltip:")
                            Spacer()
                            KeyboardShortcutField(shortcut: $settings.showTooltipShortcut)
                                .frame(width: 120)
                        }
                        .help("Global shortcut to show tooltip for current selection")
                        
                        Text("Leave empty to disable global shortcut")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                PreferencesSection("Operation Shortcuts") {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("When tooltip is visible, press these keys to trigger operations:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        VStack(alignment: .leading, spacing: 12) {
                            ShortcutRow(title: "Refine text:", shortcut: $settings.refineShortcut)
                            ShortcutRow(title: "Rephrase text:", shortcut: $settings.rephraseShortcut)
                            ShortcutRow(title: "Shorten text:", shortcut: $settings.shortenShortcut)
                            ShortcutRow(title: "Extend text:", shortcut: $settings.extendShortcut)
                        }
                    }
                }
                
                HStack {
                    Button("Reset to Defaults") {
                        settings.refineShortcut = "r"
                        settings.rephraseShortcut = "p"
                        settings.shortenShortcut = "s"
                        settings.extendShortcut = "e"
                        settings.showTooltipShortcut = ""
                    }
                    .buttonStyle(.bordered)
                    
                    Spacer()
                }
                
                Spacer()
            }
            .padding()
        }
    }
}

struct ShortcutRow: View {
    let title: String
    @Binding var shortcut: String
    
    var body: some View {
        HStack {
            Text(title)
            Spacer()
            KeyboardShortcutField(shortcut: $shortcut)
                .frame(width: 40)
        }
    }
}

struct KeyboardShortcutField: View {
    @Binding var shortcut: String
    @State private var isEditing = false
    
    var body: some View {
        TextField("", text: $shortcut)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.center)
            .font(.system(.body, design: .monospaced))
            .onReceive(shortcut.publisher.collect()) { characters in
                // Limit to single character
                if characters.count > 1 {
                    shortcut = String(characters.last ?? Character(""))
                }
            }
    }
}

// MARK: - Advanced Preferences

struct AdvancedPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    @EnvironmentObject var accessibilityManager: AccessibilityManager
    @State private var showingAccessibilityTest = false
    @State private var accessibilityTestResult = ""
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PreferencesSection("Logging & Debug") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Logging level:")
                            Spacer()
                            Picker("", selection: $settings.loggingLevel) {
                                ForEach(LogLevel.allCases, id: \.self) { level in
                                    Text(level.displayName).tag(level)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(width: 100)
                        }
                        .help("Set the verbosity of log messages")
                        
                        Toggle("Enable performance monitoring", isOn: $settings.enablePerformanceMonitoring)
                            .help("Track and log performance metrics")
                        
                        Toggle("Enable debug mode", isOn: $settings.enableDebugMode)
                            .help("Show additional debug information and features")
                        
                        Toggle("Show advanced features", isOn: $settings.showAdvancedFeatures)
                            .help("Enable experimental and advanced features")
                    }
                }
                
                PreferencesSection("System Integration") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Button("Test Accessibility") {
                                testAccessibility()
                                showingAccessibilityTest = true
                            }
                            .buttonStyle(.bordered)
                            
                            if showingAccessibilityTest {
                                Text(accessibilityTestResult)
                                    .font(.caption)
                                    .foregroundColor(accessibilityTestResult.contains("✅") ? .green : .red)
                            }
                        }
                        .help("Test accessibility permissions and functionality")
                        
                        Button("Open Accessibility Preferences") {
                            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                            NSWorkspace.shared.open(url)
                        }
                        .buttonStyle(.bordered)
                        .help("Open System Preferences to manage accessibility permissions")
                    }
                }
                
                PreferencesSection("Data Management") {
                    VStack(alignment: .leading, spacing: 12) {
                        Button("Clear API Cache") {
                            clearAPICache()
                        }
                        .buttonStyle(.bordered)
                        .help("Clear all cached API responses")
                        
                        Button("Reset Window Positions") {
                            resetWindowPositions()
                        }
                        .buttonStyle(.bordered)
                        .help("Reset all window and dialog positions to defaults")
                    }
                }
                
                if settings.enableDebugMode {
                    PreferencesSection("Debug Information") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Settings Debug Info:")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(debugInfoString())
                                .font(.system(.caption, design: .monospaced))
                                .padding(8)
                                .background(.gray.opacity(0.1))
                                .cornerRadius(4)
                                .textSelection(.enabled)
                        }
                    }
                }
                
                Spacer()
            }
            .padding()
        }
    }
    
    private func testAccessibility() {
        let result = accessibilityManager.testAccessibility()
        accessibilityTestResult = result ? "✅ Working" : "❌ Failed"
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            showingAccessibilityTest = false
        }
    }
    
    private func clearAPICache() {
        APIClient.shared.clearLocalCache()
        // Add feedback here
    }
    
    private func resetWindowPositions() {
        // Reset window positions
        UserDefaults.standard.removeObject(forKey: "NSWindow Frame QuillQuip")
        // Add feedback here
    }
    
    private func debugInfoString() -> String {
        let debugInfo = settings.getDebugInfo()
        var lines: [String] = []
        
        for (key, value) in debugInfo.sorted(by: { $0.key < $1.key }) {
            lines.append("\(key): \(value)")
        }
        
        return lines.joined(separator: "\n")
    }
}

// MARK: - Preferences Section

struct PreferencesSection<Content: View>: View {
    let title: String
    let content: Content
    
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
            
            content
        }
    }
}
