//
//  ReplacementFeedbackView.swift
//  QuillQuip
//
//  Phase 5: Visual feedback system for text replacement operations
//

import SwiftUI
import AppKit

// MARK: - Feedback Types

enum FeedbackType {
    case success
    case error
    case fallback
    case undo
    
    var color: Color {
        switch self {
        case .success: return .green
        case .error: return .red
        case .fallback: return .orange
        case .undo: return .blue
        }
    }
    
    var systemImage: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error: return "xmark.circle.fill"
        case .fallback: return "doc.on.clipboard.fill"
        case .undo: return "arrow.uturn.backward.circle.fill"
        }
    }
    
    var title: String {
        switch self {
        case .success: return "Success"
        case .error: return "Failed"
        case .fallback: return "Copied to Clipboard"
        case .undo: return "Undone"
        }
    }
}

struct FeedbackMessage {
    let type: FeedbackType
    let title: String
    let subtitle: String?
    let strategy: String?
    let applicationName: String?
    let duration: TimeInterval
    
    init(type: FeedbackType, title: String? = nil, subtitle: String? = nil, strategy: String? = nil, applicationName: String? = nil, duration: TimeInterval = 2.0) {
        self.type = type
        self.title = title ?? type.title
        self.subtitle = subtitle
        self.strategy = strategy
        self.applicationName = applicationName
        self.duration = duration
    }
}

// MARK: - Replacement Feedback View

struct ReplacementFeedbackView: View {
    let message: FeedbackMessage
    @State private var isVisible = false
    @State private var opacity: Double = 0.0
    @State private var scale: Double = 0.8
    
    var body: some View {
        VStack(spacing: 8) {
            // Icon
            Image(systemName: message.type.systemImage)
                .font(.title2)
                .foregroundColor(message.type.color)
            
            // Title
            Text(message.title)
                .font(.headline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            
            // Subtitle
            if let subtitle = message.subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            // Strategy info
            if let strategy = message.strategy {
                Text("Using: \(strategy)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            // Application info
            if let appName = message.applicationName {
                Text("in \(appName)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
        .scaleEffect(scale)
        .opacity(opacity)
        .onAppear {
            animateIn()
        }
    }
    
    private func animateIn() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            opacity = 1.0
            scale = 1.0
        }
        
        // Auto-dismiss after duration
        DispatchQueue.main.asyncAfter(deadline: .now() + message.duration) {
            animateOut()
        }
    }
    
    private func animateOut() {
        withAnimation(.easeInOut(duration: 0.2)) {
            opacity = 0.0
            scale = 0.9
        }
    }
}

// MARK: - Feedback Manager

class ReplacementFeedbackManager: ObservableObject {
    @Published var currentFeedback: FeedbackMessage?
    @Published var feedbackHistory: [FeedbackMessage] = []
    
    private let maxHistoryCount = 10
    
    func showFeedback(_ message: FeedbackMessage) {
        currentFeedback = message
        
        // Add to history
        feedbackHistory.insert(message, at: 0)
        if feedbackHistory.count > maxHistoryCount {
            feedbackHistory = Array(feedbackHistory.prefix(maxHistoryCount))
        }
        
        // Clear after duration + animation time
        DispatchQueue.main.asyncAfter(deadline: .now() + message.duration + 0.5) {
            if self.currentFeedback?.title == message.title {
                self.currentFeedback = nil
            }
        }
    }
    
    func showSuccess(title: String = "Text replaced successfully", strategy: String? = nil, applicationName: String? = nil) {
        let message = FeedbackMessage(
            type: .success,
            title: title,
            strategy: strategy,
            applicationName: applicationName
        )
        showFeedback(message)
    }
    
    func showError(title: String = "Text replacement failed", error: String? = nil, strategy: String? = nil) {
        let message = FeedbackMessage(
            type: .error,
            title: title,
            subtitle: error,
            strategy: strategy,
            duration: 3.0 // Show errors longer
        )
        showFeedback(message)
    }
    
    func showFallback(title: String = "Copied to clipboard", subtitle: String = "Please paste manually") {
        let message = FeedbackMessage(
            type: .fallback,
            title: title,
            subtitle: subtitle,
            duration: 2.5
        )
        showFeedback(message)
    }
    
    func showUndo(title: String = "Changes undone", strategy: String? = nil) {
        let message = FeedbackMessage(
            type: .undo,
            title: title,
            strategy: strategy,
            duration: 1.5
        )
        showFeedback(message)
    }
    
    func clearFeedback() {
        currentFeedback = nil
    }
    
    func clearHistory() {
        feedbackHistory.removeAll()
    }
}

// MARK: - Feedback Overlay Window

class FeedbackOverlayWindow: NSWindow {
    private let feedbackManager: ReplacementFeedbackManager
    private var hostingController: NSHostingController<FeedbackOverlayView>?
    
    init(feedbackManager: ReplacementFeedbackManager) {
        self.feedbackManager = feedbackManager
        
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        setupWindow()
        setupContent()
    }
    
    private func setupWindow() {
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        isOpaque = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .stationary]
        
        // Position at top center of screen
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let windowSize = NSSize(width: 300, height: 150)
            let origin = NSPoint(
                x: screenFrame.midX - windowSize.width / 2,
                y: screenFrame.maxY - windowSize.height - 100
            )
            
            setFrame(NSRect(origin: origin, size: windowSize), display: true)
        }
    }
    
    private func setupContent() {
        let overlayView = FeedbackOverlayView(feedbackManager: feedbackManager)
        hostingController = NSHostingController(rootView: overlayView)
        
        if let hostingView = hostingController?.view {
            hostingView.wantsLayer = true
            hostingView.layer?.backgroundColor = .clear
            self.contentView = hostingView
        }
    }
    
    func showFeedback(_ message: FeedbackMessage) {
        feedbackManager.showFeedback(message)
        
        if !isVisible {
            makeKeyAndOrderFront(nil)
        }
        
        // Hide window after feedback duration
        DispatchQueue.main.asyncAfter(deadline: .now() + message.duration + 1.0) {
            self.orderOut(nil)
        }
    }
}

// MARK: - Feedback Overlay View

struct FeedbackOverlayView: View {
    @ObservedObject var feedbackManager: ReplacementFeedbackManager
    
    var body: some View {
        ZStack {
            if let feedback = feedbackManager.currentFeedback {
                ReplacementFeedbackView(message: feedback)
                    .transition(.asymmetric(
                        insertion: .scale.combined(with: .opacity),
                        removal: .scale.combined(with: .opacity)
                    ))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.clear)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: feedbackManager.currentFeedback != nil)
    }
}

// MARK: - Global Feedback System

class GlobalFeedbackSystem {
    static let shared = GlobalFeedbackSystem()
    
    private let feedbackManager = ReplacementFeedbackManager()
    private lazy var overlayWindow = FeedbackOverlayWindow(feedbackManager: feedbackManager)
    
    private init() {
        setupNotificationObservers()
    }
    
    private func setupNotificationObservers() {
        // Listen for text replacement success
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReplacementSuccess),
            name: .textReplacementSuccess,
            object: nil
        )
        
        // Listen for text replacement failure
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReplacementFailure),
            name: .textReplacementFailed,
            object: nil
        )
        
        // Listen for fallback notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReplacementFallback),
            name: .textReplacementFallback,
            object: nil
        )
    }
    
    @objc private func handleReplacementSuccess(_ notification: Notification) {
        guard let userInfo = notification.userInfo else { return }
        
        let strategy = userInfo["strategy"] as? String
        let operation = userInfo["operation"] as? String
        
        let title = "✅ \(operation?.capitalized ?? "Text") applied successfully"
        
        feedbackManager.showSuccess(
            title: title,
            strategy: strategy
        )
        
        overlayWindow.showFeedback(feedbackManager.currentFeedback!)
    }
    
    @objc private func handleReplacementFailure(_ notification: Notification) {
        guard let userInfo = notification.userInfo else { return }
        
        let error = userInfo["error"] as? String
        let strategy = userInfo["strategy"] as? String
        
        feedbackManager.showError(
            title: "❌ Text replacement failed",
            error: error,
            strategy: strategy
        )
        
        overlayWindow.showFeedback(feedbackManager.currentFeedback!)
    }
    
    @objc private func handleReplacementFallback(_ notification: Notification) {
        guard let userInfo = notification.userInfo else { return }
        
        let message = userInfo["message"] as? String ?? "Text copied to clipboard"
        
        feedbackManager.showFallback(
            title: "📋 Fallback mode",
            subtitle: message
        )
        
        overlayWindow.showFeedback(feedbackManager.currentFeedback!)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
