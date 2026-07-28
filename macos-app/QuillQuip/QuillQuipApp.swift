//
//  QuillQuipApp.swift
//  QuillQuip
//
//  Phase 6: Fully polished application with enhanced animations and window management

import SwiftUI
import AppKit

final class QuillQuipAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // NSApp is only safe after launch — calling it in App.init() crashes.
        NSApp.setActivationPolicy(.accessory)
        NSApp.appearance = nil
        NSWindow.allowsAutomaticWindowTabbing = false
        
        // Menu-bar agents must not auto-quit when the settings window closes.
        ProcessInfo.processInfo.disableSuddenTermination()
        ProcessInfo.processInfo.disableAutomaticTermination("QuillQuip menu bar agent")
        
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            VisualPolishManager.shared.globalAnimationsEnabled = true
        }
        
        print("✨ QuillQuip menu bar agent ready")
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct QuillQuipApp: App {
    @NSApplicationDelegateAdaptor(QuillQuipAppDelegate.self) private var appDelegate
    
    @StateObject private var accessibilityManager = AccessibilityManager()
    @StateObject private var textMonitor = TextSelectionMonitor()
    @StateObject private var apiClient = APIClient.shared
    @StateObject private var tooltipManager: TooltipManager
    @StateObject private var settings = QuillQuipSettings.shared
    @StateObject private var windowManager = QuillQuipWindowManager.shared
    @StateObject private var visualPolish = VisualPolishManager.shared
    @StateObject private var activityTracker = ActivityTracker.shared
    @StateObject private var performanceMonitor = PerformanceMonitor.shared
    @StateObject private var errorManager = ErrorManager.shared
    
    init() {
        let apiClientInstance = APIClient.shared
        _tooltipManager = StateObject(wrappedValue: TooltipManager(apiClient: apiClientInstance))
        
        _ = GlobalFeedbackSystem.shared
        QuillQuipSettings.shared.migrateSettingsIfNeeded()
        
        if QuillQuipSettings.shared.enablePerformanceMonitoring {
            PerformanceMonitor.shared.startMonitoring()
        }
        
        print("🦙 QuillQuip starting...")
    }
    
    private func setupDependencies() {
        textMonitor.setAccessibilityManager(accessibilityManager)
        
        if settings.isEnabled {
            if accessibilityManager.hasPermissions {
                textMonitor.startMonitoring()
                print("👀 Text selection monitoring started")
            } else {
                accessibilityManager.requestPermissions()
                print("⚠️ Accessibility permissions needed before monitoring can start")
            }
        }
        
        Task {
            _ = await apiClient.checkHealth()
        }
        
        print("🔗 Dependencies configured")
    }
    
    var body: some Scene {
        // Settings/status window (also used to bootstrap monitoring onAppear)
        WindowGroup {
            PolishedContentView()
                .environmentObject(accessibilityManager)
                .environmentObject(textMonitor)
                .environmentObject(apiClient)
                .environmentObject(tooltipManager)
                .environmentObject(settings)
                .environmentObject(windowManager)
                .environmentObject(visualPolish)
                .environmentObject(activityTracker)
                .environmentObject(performanceMonitor)
                .environmentObject(errorManager)
                .frame(width: 450, height: 550)
                .onAppear {
                    setupDependencies()
                }
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
        
        MenuBarExtra("QuillQuip", systemImage: "pencil.circle") {
            EnhancedMenuBarView()
                .environmentObject(accessibilityManager)
                .environmentObject(textMonitor)
                .environmentObject(apiClient)
                .environmentObject(tooltipManager)
                .environmentObject(settings)
                .environmentObject(windowManager)
                .environmentObject(visualPolish)
                .environmentObject(activityTracker)
                .environmentObject(performanceMonitor)
                .environmentObject(errorManager)
                .onAppear {
                    // Menu bar can appear without the settings window; ensure monitoring starts.
                    setupDependencies()
                }
        }
        .menuBarExtraStyle(.menu)
    }
}
