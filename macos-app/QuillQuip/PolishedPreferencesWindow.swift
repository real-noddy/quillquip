//
//  PolishedPreferencesWindow.swift
//  QuillQuip
//
//  Phase 6: Enhanced preferences window with smooth animations and visual polish
//

import SwiftUI

struct PolishedPreferencesWindow: View {
    @StateObject private var settings = QuillQuipSettings.shared
    @Environment(\.presentationMode) var presentationMode
    
    @State private var selectedTab: PreferencesTab = .general
    @State private var tabTransition: AnyTransition = .opacity
    @State private var showingResetAlert = false
    @State private var showingImportPicker = false
    @State private var showingExportPicker = false
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var settingsChanged = false
    @State private var saveIndicatorOpacity = 0.0
    
    // Animation states
    @State private var sidebarOffset: CGFloat = -200
    @State private var contentOffset: CGFloat = 50
    @State private var contentOpacity: Double = 0.0
    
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
        
        var description: String {
            switch self {
            case .general: return "Basic QuillQuip settings"
            case .aiSettings: return "AI model configuration"
            case .appearance: return "Visual customization"
            case .shortcuts: return "Keyboard shortcuts"
            case .advanced: return "Advanced options"
            }
        }
    }
    
    var body: some View {
        GeometryReader { geometry in
            HSplitView {
                // Animated Sidebar
                sidebarSection
                    .frame(width: 200)
                    .background(sidebarBackground)
                    .offset(x: sidebarOffset)
                
                // Content Area with animated transitions
                contentSection
                    .frame(minWidth: 500)
                    .offset(x: contentOffset)
                    .opacity(contentOpacity)
            }
            .frame(width: 750, height: 550)
            .background(windowBackground)
            .onAppear {
                appearAnimation()
            }
        }
        .alert("Reset Settings", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                withAnimation(AnimationConfig.smooth) {
                    settings.resetToDefaults()
                    showSaveIndicator()
                }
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
        .onReceive(settings.objectWillChange) { _ in
            settingsChanged = true
            showSaveIndicator()
        }
    }
    
    // MARK: - Sidebar Section
    
    private var sidebarSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            headerSection
            
            Divider()
                .padding(.horizontal)
            
            // Tab Navigation with animations
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(PreferencesTab.allCases, id: \.self) { tab in
                        AnimatedTabButton(
                            tab: tab,
                            isSelected: selectedTab == tab,
                            onSelect: {
                                selectTab(tab)
                            }
                        )
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 16)
            }
            
            Spacer()
            
            // Footer with action buttons
            footerSection
        }
    }
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // App icon placeholder with animation
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [.blue, .blue.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text("🦙")
                            .font(.title2)
                    )
                    .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("QuillQuip")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    AnimatedTextFade(trigger: selectedTab) {
                        Text(selectedTab.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Save indicator
                if saveIndicatorOpacity > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Saved")
                            .font(.caption2)
                    }
                    .opacity(saveIndicatorOpacity)
                    .scaleEffect(saveIndicatorOpacity)
                    .animation(AnimationConfig.bouncy, value: saveIndicatorOpacity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
        }
    }
    
    private var footerSection: some View {
        VStack(spacing: 12) {
            Divider()
                .padding(.horizontal)
            
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    SpringyButton {
                        Text("Reset")
                            .font(.caption)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(.red.opacity(0.1))
                            .cornerRadius(6)
                    } action: {
                        showingResetAlert = true
                    }
                    
                    SpringyButton {
                        Text("Export")
                            .font(.caption)
                            .foregroundColor(.blue)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(.blue.opacity(0.1))
                            .cornerRadius(6)
                    } action: {
                        exportSettings()
                    }
                }
                
                SpringyButton {
                    Text("Import Settings")
                        .font(.caption)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(.gray.opacity(0.1))
                        .cornerRadius(6)
                } action: {
                    showingImportPicker = true
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }
    
    // MARK: - Content Section
    
    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Content area with animated transitions
            Group {
                switch selectedTab {
                case .general:
                    PolishedGeneralPreferencesView()
                case .aiSettings:
                    PolishedAISettingsPreferencesView()
                case .appearance:
                    PolishedAppearancePreferencesView()
                case .shortcuts:
                    PolishedShortcutsPreferencesView()
                case .advanced:
                    PolishedAdvancedPreferencesView()
                }
            }
            .environmentObject(settings)
            .transition(tabTransition)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
            
            Divider()
            
            // Bottom action bar
            bottomActionBar
        }
    }
    
    private var bottomActionBar: some View {
        HStack {
            if settingsChanged {
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.caption2)
                        .foregroundColor(.orange)
                        .scaleEffect(0.8)
                    
                    Text("Unsaved changes")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .transition(.opacity.combined(with: .scale))
            }
            
            Spacer()
            
            SpringyButton {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                    Text("Done")
                        .fontWeight(.medium)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.blue)
                .foregroundColor(.white)
                .cornerRadius(8)
            } action: {
                closeWindow()
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(.regularMaterial)
    }
    
    // MARK: - Background Views
    
    private var sidebarBackground: some View {
        VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow)
            .overlay(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.05)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
    }
    
    private var windowBackground: some View {
        VisualEffectBlur(material: .windowBackground, blendingMode: .behindWindow)
    }
    
    // MARK: - Animation Methods
    
    private func appearAnimation() {
        // Staggered entrance animation
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            sidebarOffset = 0
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                contentOffset = 0
                contentOpacity = 1.0
            }
        }
    }
    
    private func selectTab(_ tab: PreferencesTab) {
        guard tab != selectedTab else { return }
        
        // Determine transition direction
        let currentIndex = PreferencesTab.allCases.firstIndex(of: selectedTab) ?? 0
        let newIndex = PreferencesTab.allCases.firstIndex(of: tab) ?? 0
        
        tabTransition = newIndex > currentIndex 
            ? .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
            : .asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing))
        
        withAnimation(AnimationConfig.smooth) {
            selectedTab = tab
        }
        
        HapticFeedback.shared.selection()
    }
    
    private func showSaveIndicator() {
        withAnimation(AnimationConfig.bouncy) {
            saveIndicatorOpacity = 1.0
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(AnimationConfig.smooth) {
                saveIndicatorOpacity = 0.0
                settingsChanged = false
            }
        }
    }
    
    private func closeWindow() {
        withAnimation(AnimationConfig.smooth) {
            contentOffset = 50
            contentOpacity = 0.0
            sidebarOffset = -200
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            presentationMode.wrappedValue.dismiss()
        }
    }
    
    // MARK: - Settings Actions
    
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
                        HapticFeedback.shared.success()
                    } catch {
                        alertMessage = "Failed to export settings: \(error.localizedDescription)"
                        showingAlert = true
                        HapticFeedback.shared.error()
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
                withAnimation(AnimationConfig.smooth) {
                    if settings.importSettings(from: data) {
                        alertMessage = "Settings imported successfully!"
                        HapticFeedback.shared.success()
                        showSaveIndicator()
                    } else {
                        alertMessage = "Failed to import settings. Please check the file format."
                        HapticFeedback.shared.error()
                    }
                }
                showingAlert = true
            } catch {
                alertMessage = "Failed to read settings file: \(error.localizedDescription)"
                showingAlert = true
                HapticFeedback.shared.error()
            }
            
        case .failure(let error):
            alertMessage = "Import cancelled: \(error.localizedDescription)"
            showingAlert = true
        }
    }
}

// MARK: - Animated Tab Button

struct AnimatedTabButton: View {
    let tab: PolishedPreferencesWindow.PreferencesTab
    let isSelected: Bool
    let onSelect: () -> Void
    
    @State private var isHovered = false
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: tab.icon)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 20)
                    .foregroundColor(iconColor)
                    .scaleEffect(isSelected ? 1.1 : 1.0)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(textColor)
                    
                    if isHovered || isSelected {
                        Text(tab.description)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
                    }
                }
                
                Spacer()
                
                if isSelected {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.blue)
                        .frame(width: 3, height: 20)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(backgroundColor)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(borderColor, lineWidth: isSelected ? 1.5 : 0)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AnimationConfig.snappy) {
                isHovered = hovering
            }
        }
        .scaleEffect(isHovered && !isSelected ? 1.02 : 1.0)
        .animation(AnimationConfig.smooth, value: isSelected)
        .animation(AnimationConfig.snappy, value: isHovered)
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
    
    private var borderColor: Color {
        if isSelected {
            return .blue.opacity(0.3)
        } else {
            return .clear
        }
    }
}

// MARK: - Visual Effect Blur

struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Polished Preference Content Views

// These would be enhanced versions of the existing preference views with animations
struct PolishedGeneralPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PolishedPreferencesSection("QuillQuip Control") {
                    VStack(alignment: .leading, spacing: 16) {
                        AnimatedToggle(
                            "Enable QuillQuip",
                            isOn: $settings.isEnabled,
                            description: "Master switch to enable/disable QuillQuip functionality"
                        )
                        
                        AnimatedToggle(
                            "Start QuillQuip at login",
                            isOn: $settings.startAtLogin,
                            description: "Automatically start QuillQuip when you log into your Mac"
                        )
                        .disabled(!settings.isEnabled)
                    }
                }
                
                PolishedPreferencesSection("Tooltip Behavior") {
                    VStack(alignment: .leading, spacing: 20) {
                        AnimatedToggle(
                            "Show tooltip automatically on text selection",
                            isOn: $settings.showTooltipAutomatically,
                            description: "Automatically show tooltip when text is selected"
                        )
                        .disabled(!settings.isEnabled)
                        
                        AnimatedSlider(
                            title: "Tooltip delay",
                            value: $settings.tooltipDelay,
                            range: 0.1...2.0,
                            step: 0.1,
                            suffix: "s",
                            description: "How long to wait before showing the tooltip"
                        )
                        .disabled(!settings.isEnabled || !settings.showTooltipAutomatically)
                        
                        AnimatedPicker(
                            title: "Auto-hide after",
                            selection: $settings.autoHideDelay,
                            description: "Automatically hide tooltip after this duration"
                        ) {
                            ForEach(AutoHideDelay.allCases, id: \.self) { delay in
                                Text(delay.displayName).tag(delay)
                            }
                        }
                        .disabled(!settings.isEnabled)
                    }
                }
            }
            .padding()
        }
    }
}

struct PolishedAISettingsPreferencesView: View {
    @EnvironmentObject var settings: QuillQuipSettings
    @State private var isTestingConnection = false
    @State private var connectionTestResult: String?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PolishedPreferencesSection("API Configuration") {
                    VStack(alignment: .leading, spacing: 16) {
                        AnimatedTextField(
                            title: "API Endpoint",
                            text: $settings.apiEndpoint,
                            placeholder: "http://127.0.0.1:8000",
                            description: "The URL where QuillQuip backend is running"
                        )
                        
                        HStack(spacing: 12) {
                            SpringyButton {
                                HStack(spacing: 6) {
                                    if isTestingConnection {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text("Testing...")
                                    } else {
                                        Image(systemName: "network")
                                        Text("Test Connection")
                                    }
                                }
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(.blue.opacity(0.1))
                                .foregroundColor(.blue)
                                .cornerRadius(6)
                            } action: {
                                testConnection()
                            }
                            .disabled(isTestingConnection || settings.apiEndpoint.isEmpty)
                            
                            if let result = connectionTestResult {
                                HStack(spacing: 4) {
                                    Image(systemName: result.contains("✅") ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundColor(result.contains("✅") ? .green : .red)
                                    Text(result)
                                }
                                .font(.caption)
                                .transition(.opacity.combined(with: .scale))
                            }
                        }
                    }
                }
                
                // Additional AI settings sections...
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
                withAnimation(AnimationConfig.smooth) {
                    isTestingConnection = false
                    if result.success {
                        connectionTestResult = "✅ Connected"
                        HapticFeedback.shared.success()
                    } else {
                        connectionTestResult = "❌ Failed"
                        HapticFeedback.shared.error()
                    }
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    withAnimation(AnimationConfig.smooth) {
                        connectionTestResult = nil
                    }
                }
            }
        }
    }
}

// Placeholder implementations for other preference views
struct PolishedAppearancePreferencesView: View {
    var body: some View {
        Text("Appearance preferences with animations")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PolishedShortcutsPreferencesView: View {
    var body: some View {
        Text("Shortcuts preferences with animations")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PolishedAdvancedPreferencesView: View {
    var body: some View {
        Text("Advanced preferences with animations")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Helper Views

struct PolishedPreferencesSection<Content: View>: View {
    let title: String
    let content: Content
    
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            content
                .padding(20)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(.gray.opacity(0.2), lineWidth: 1)
                )
        }
    }
}

struct AnimatedToggle: View {
    let title: String
    @Binding var isOn: Bool
    let description: String?
    
    init(_ title: String, isOn: Binding<Bool>, description: String? = nil) {
        self.title = title
        self._isOn = isOn
        self.description = description
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .fontWeight(.medium)
                
                Spacer()
                
                Toggle("", isOn: $isOn)
                    .toggleStyle(.switch)
                    .scaleEffect(0.8)
            }
            
            if let description = description {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct AnimatedSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let suffix: String
    let description: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("\(value, specifier: "%.1f")\(suffix)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
            
            Slider(value: $value, in: range, step: step)
                .accentColor(.blue)
            
            if let description = description {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct AnimatedTextField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    let description: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .fontWeight(.medium)
            
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
            
            if let description = description {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct AnimatedPicker<Content: View, Selection: Hashable>: View {
    let title: String
    @Binding var selection: Selection
    let description: String?
    let content: Content
    
    init(title: String, selection: Binding<Selection>, description: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self._selection = selection
        self.description = description
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .fontWeight(.medium)
            
            Picker("", selection: $selection) {
                content
            }
            .pickerStyle(.menu)
            
            if let description = description {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}
