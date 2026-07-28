//
//  WindowManager.swift
//  QuillQuip
//
//  Phase 6: Advanced window management and visual coordination system
//

import SwiftUI
import AppKit

// MARK: - Enhanced Window Manager

class QuillQuipWindowManager: ObservableObject {
    @Published var activeWindows: [String: WindowInfo] = [:]
    @Published var tooltipState: TooltipState = .hidden
    @Published var preferencesState: WindowState = .closed
    
    private var tooltipWindow: EnhancedTooltipWindow?
    private var preferencesWindow: NSWindow?
    private var aboutWindow: NSWindow?
    
    static let shared = QuillQuipWindowManager()
    
    enum TooltipState {
        case hidden
        case appearing
        case visible
        case processing
        case disappearing
    }
    
    enum WindowState {
        case closed
        case opening
        case open
        case closing
    }
    
    struct WindowInfo {
        let identifier: String
        var frame: CGRect
        var isVisible: Bool
        var animationState: AnimationState
        var lastInteraction: Date
        var zLevel: Int
        
        init(identifier: String, frame: CGRect = .zero) {
            self.identifier = identifier
            self.frame = frame
            self.isVisible = false
            self.animationState = .idle
            self.lastInteraction = Date()
            self.zLevel = 0
        }
    }
    
    private init() {
        setupNotificationObservers()
    }
    
    // MARK: - Tooltip Management
    
    func showTooltip(for text: String, at coordinates: CGPoint) {
        let settings = QuillQuipSettings.shared
        guard settings.isEnabled, settings.showTooltipAutomatically else {
            print("ℹ️ Tooltip suppressed by settings")
            return
        }
        
        // Hide existing tooltip
        hideTooltip()
        
        tooltipState = .appearing
        
        // Create SwiftUI content
        let contentView = NSHostingView(rootView: 
            EnhancedTooltipView(selectedText: text)
                .environmentObject(APIClient.shared)
                .environmentObject(QuillQuipSettings.shared)
        )
        
        // Calculate size
        contentView.frame = NSRect(x: 0, y: 0, width: 320, height: 400)
        
        // Create and show window without stealing key focus from the source app
        tooltipWindow = EnhancedTooltipWindow(contentView: contentView, at: coordinates)
        tooltipWindow?.orderFrontRegardless()
        
        // Update state
        activeWindows["tooltip"] = WindowInfo(identifier: "tooltip", frame: tooltipWindow?.frame ?? .zero)
        activeWindows["tooltip"]?.isVisible = true
        activeWindows["tooltip"]?.animationState = .appearing
        
        // Transition to visible after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.tooltipState = .visible
            self.activeWindows["tooltip"]?.animationState = .visible
        }
        
        print("✅ Enhanced tooltip shown at \(coordinates)")
    }
    
    func hideTooltip() {
        guard tooltipState != .hidden && tooltipState != .disappearing else { return }
        
        tooltipState = .disappearing
        activeWindows["tooltip"]?.animationState = .disappearing
        
        tooltipWindow?.animateOut { [weak self] in
            self?.tooltipWindow?.close()
            self?.tooltipWindow = nil
            self?.activeWindows.removeValue(forKey: "tooltip")
            self?.tooltipState = .hidden
        }
        
        print("✅ Enhanced tooltip hidden")
    }
    
    func updateTooltipProcessingState(_ isProcessing: Bool) {
        if isProcessing {
            tooltipState = .processing
        } else if tooltipState == .processing {
            tooltipState = .visible
        }
    }
    
    // MARK: - Preferences Window Management
    
    func showPreferences() {
        guard preferencesState == .closed else { return }
        
        preferencesState = .opening
        
        let contentView = NSHostingView(rootView:
            PolishedPreferencesWindow()
                .onAppear {
                    // Window appeared
                }
                .onDisappear {
                    self.preferencesState = .closed
                    self.activeWindows.removeValue(forKey: "preferences")
                }
        )
        
        // Create window with enhanced styling
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 750, height: 550),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        window.contentView = contentView
        window.title = "QuillQuip Preferences"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.center()
        
        // Enhanced window appearance
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        
        // Show with animation
        window.alphaValue = 0.0
        window.makeKeyAndOrderFront(nil)
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1.0
        }
        
        preferencesWindow = window
        activeWindows["preferences"] = WindowInfo(identifier: "preferences", frame: window.frame)
        activeWindows["preferences"]?.isVisible = true
        
        preferencesState = .open
        
        print("✅ Enhanced preferences window shown")
    }
    
    func hidePreferences() {
        guard let window = preferencesWindow, preferencesState == .open else { return }
        
        preferencesState = .closing
        activeWindows["preferences"]?.animationState = .disappearing
        
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().alphaValue = 0.0
        }) { [weak self] in
            window.close()
            self?.preferencesWindow = nil
            self?.activeWindows.removeValue(forKey: "preferences")
            self?.preferencesState = .closed
        }
        
        print("✅ Enhanced preferences window hidden")
    }
    
    // MARK: - About Window Management
    
    func showAboutWindow() {
        guard aboutWindow == nil else {
            aboutWindow?.makeKeyAndOrderFront(nil)
            return
        }
        
        let contentView = NSHostingView(rootView:
            EnhancedAboutWindow()
        )
        
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 500),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        window.contentView = contentView
        window.title = "About QuillQuip"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.center()
        
        // Enhanced styling
        window.backgroundColor = .clear
        window.hasShadow = true
        
        aboutWindow = window
        window.makeKeyAndOrderFront(nil)
        
        activeWindows["about"] = WindowInfo(identifier: "about", frame: window.frame)
        activeWindows["about"]?.isVisible = true
        
        print("✅ About window shown")
    }
    
    // MARK: - General Window Management
    
    func bringToFront(_ windowId: String) {
        switch windowId {
        case "tooltip":
            tooltipWindow?.makeKeyAndOrderFront(nil)
        case "preferences":
            preferencesWindow?.makeKeyAndOrderFront(nil)
        case "about":
            aboutWindow?.makeKeyAndOrderFront(nil)
        default:
            break
        }
        
        activeWindows[windowId]?.lastInteraction = Date()
    }
    
    func closeAllWindows() {
        hideTooltip()
        hidePreferences()
        aboutWindow?.close()
        aboutWindow = nil
        activeWindows.removeAll()
        
        print("✅ All windows closed")
    }
    
    func getWindowInfo() -> [String: Any] {
        return [
            "activeWindows": activeWindows.count,
            "tooltipState": String(describing: tooltipState),
            "preferencesState": String(describing: preferencesState),
            "windowList": activeWindows.keys.sorted()
        ]
    }
    
    // MARK: - Smart Positioning
    
    func getSmartPosition(for windowSize: CGSize, near point: CGPoint) -> CGPoint {
        guard let screen = NSScreen.main else { return point }
        
        let screenFrame = screen.visibleFrame
        let margin: CGFloat = 20
        
        var position = point
        
        // Adjust horizontal position
        if position.x + windowSize.width > screenFrame.maxX - margin {
            position.x = max(screenFrame.minX + margin, position.x - windowSize.width - 20)
        }
        
        // Adjust vertical position
        if position.y - windowSize.height < screenFrame.minY + margin {
            position.y = min(screenFrame.maxY - margin, position.y + windowSize.height + 20)
        }
        
        return position
    }
    
    // MARK: - Notification Handling
    
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: .textSelected,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let text = userInfo["text"] as? String,
                  let coordinatesValue = userInfo["coordinates"] as? NSValue else { return }
            
            let coordinates = coordinatesValue.pointValue
            // Require backend connectivity for the rewrite loop
            guard APIClient.shared.isConnected else {
                print("⚠️ Backend offline — skipping tooltip")
                return
            }
            self?.showTooltip(for: text, at: coordinates)
        }
        
        NotificationCenter.default.addObserver(
            forName: .dismissTooltip,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hideTooltip()
        }
        
        NotificationCenter.default.addObserver(
            forName: .openPreferences,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showPreferences()
        }
        
        // Handle application lifecycle
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.closeAllWindows()
        }
        
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Optionally hide tooltip when app loses focus
            if QuillQuipSettings.shared.autoHideDelay.timeInterval != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    if NSApp.isActive == false {
                        self?.hideTooltip()
                    }
                }
            }
        }
    }
}

// MARK: - Enhanced About Window

struct EnhancedAboutWindow: View {
    @Environment(\.presentationMode) var presentationMode
    @State private var logoScale: Double = 0.8
    @State private var textOpacity: Double = 0.0
    @State private var showCredits = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with animated logo
            VStack(spacing: 24) {
                // Logo area
                VStack(spacing: 16) {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(
                            LinearGradient(
                                colors: [.blue, .blue.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 80, height: 80)
                        .overlay(
                            Text("🦙")
                                .font(.system(size: 40))
                        )
                        .shadow(color: .blue.opacity(0.3), radius: 10, x: 0, y: 5)
                        .scaleEffect(logoScale)
                    
                    VStack(spacing: 8) {
                        Text("QuillQuip")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text("AI-Powered Writing Assistant")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .opacity(textOpacity)
                }
                
                // Feature highlights
                VStack(alignment: .leading, spacing: 12) {
                    FeatureRow(icon: "shield.checkerboard", text: "Private, local AI processing")
                    FeatureRow(icon: "macwindow.on.rectangle", text: "Works across all macOS applications")
                    FeatureRow(icon: "wand.and.rays", text: "Four intelligent text operations")
                    FeatureRow(icon: "accessibility", text: "System-wide accessibility integration")
                }
                .padding(.horizontal, 20)
                .opacity(textOpacity)
            }
            .padding(.top, 40)
            .padding(.bottom, 30)
            
            Divider()
            
            // Footer with actions
            HStack(spacing: 16) {
                SpringyButton {
                    Text("Credits")
                        .font(.caption)
                        .foregroundColor(.blue)
                } action: {
                    showCredits.toggle()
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
            .padding(20)
            .background(.regularMaterial)
        }
        .background(
            VisualEffectBlur(material: .windowBackground, blendingMode: .behindWindow)
        )
        .onAppear {
            animateAppearance()
        }
        .sheet(isPresented: $showCredits) {
            CreditsView()
        }
    }
    
    private func animateAppearance() {
        withAnimation(.spring(response: 0.8, dampingFraction: 0.6).delay(0.1)) {
            logoScale = 1.0
        }
        
        withAnimation(.easeOut(duration: 0.6).delay(0.3)) {
            textOpacity = 1.0
        }
    }
    
    private func closeWindow() {
        NSApp.keyWindow?.close()
    }
}

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.blue)
                .frame(width: 20)
            
            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
            
            Spacer()
        }
    }
}

struct CreditsView: View {
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Credits & Acknowledgments")
                .font(.title2)
                .fontWeight(.semibold)
                .padding(.bottom, 10)
            
            VStack(alignment: .leading, spacing: 16) {
                CreditSection(title: "Development") {
                    Text("QuillQuip Development Team")
                    Text("SwiftUI & AI Integration")
                }
                
                CreditSection(title: "AI Model") {
                    Text("GPT-OSS 20B Language Model")
                    Text("HuggingFace Transformers")
                }
                
                CreditSection(title: "Frameworks") {
                    Text("SwiftUI - Apple Inc.")
                    Text("FastAPI - Sebastian Ramirez")
                    Text("macOS Accessibility APIs")
                }
                
                CreditSection(title: "Design Inspiration") {
                    Text("macOS Human Interface Guidelines")
                    Text("Community feedback and testing")
                }
            }
            
            Spacer()
            
            HStack {
                Spacer()
                Button("Done") {
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 400, height: 400)
    }
}

struct CreditSection<Content: View>: View {
    let title: String
    let content: Content
    
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
            
            VStack(alignment: .leading, spacing: 2) {
                content
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Global Visual Polish

class VisualPolishManager: ObservableObject {
    @Published var globalAnimationsEnabled = true
    @Published var reducedMotion = false
    @Published var currentTheme: ColorScheme = .light
    
    static let shared = VisualPolishManager()
    
    private init() {
        checkSystemSettings()
        setupSystemObservers()
    }
    
    private func checkSystemSettings() {
        // Check for reduced motion preference
        reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        
        // Check system appearance
        let appearance = NSApp.effectiveAppearance
        currentTheme = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }
    
    private func setupSystemObservers() {
        // Observe system appearance changes
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.checkSystemSettings()
        }
        
        // Observe accessibility changes
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.checkSystemSettings()
        }
    }
    
    func getOptimalAnimationDuration(base: Double) -> Double {
        if reducedMotion {
            return base * 0.3 // Much faster for accessibility
        } else if globalAnimationsEnabled {
            return base
        } else {
            return 0.0 // Instant
        }
    }
}

// MARK: - Window State Persistence

extension QuillQuipWindowManager {
    private struct PersistedWindowState: Codable {
        let frame: String
        let isVisible: Bool
        let lastInteraction: TimeInterval
    }
    
    func saveWindowStates() {
        let encoder = JSONEncoder()
        var stateData: [String: PersistedWindowState] = [:]
        
        for (key, info) in activeWindows {
            stateData[key] = PersistedWindowState(
                frame: NSStringFromRect(info.frame),
                isVisible: info.isVisible,
                lastInteraction: info.lastInteraction.timeIntervalSince1970
            )
        }
        
        if let data = try? encoder.encode(stateData) {
            UserDefaults.standard.set(data, forKey: "QuillQuipWindowStates")
        }
    }
    
    func restoreWindowStates() {
        guard let data = UserDefaults.standard.data(forKey: "QuillQuipWindowStates") else { return }
        
        let decoder = JSONDecoder()
        if let stateData = try? decoder.decode([String: PersistedWindowState].self, from: data) {
            // Restore window positions and states
            for (windowId, state) in stateData {
                let frame = NSRectFromString(state.frame)
                var windowInfo = WindowInfo(identifier: windowId, frame: frame)
                windowInfo.isVisible = state.isVisible
                windowInfo.lastInteraction = Date(timeIntervalSince1970: state.lastInteraction)
                activeWindows[windowId] = windowInfo
            }
        }
    }
}
