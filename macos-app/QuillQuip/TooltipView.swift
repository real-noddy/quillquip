//
//  TooltipView.swift
//  QuillQuip
//
//  Tooltip view for displaying text processing options when text is selected

import SwiftUI
import AppKit

struct TooltipView: View {
    let selectedText: String
    @EnvironmentObject var apiClient: APIClient
    
    @State private var isProcessing = false
    @State private var processedText = ""
    @State private var currentOperation: APIClient.TextOperation?
    @State private var showingResult = false
    
    // Text Replacement
    @StateObject private var textReplacementEngine = TextReplacementEngine()
    @StateObject private var applicationDetector = ApplicationDetector()
    @State private var replacementResult: ReplacementResult?
    @State private var currentAppCapability: ApplicationCapability?
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: "pencil.circle.fill")
                    .foregroundColor(.blue)
                Text("QuillQuip")
                    .font(.headline)
                    .fontWeight(.semibold)
                Spacer()
                Button(action: dismissTooltip) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            
            // Selected text preview
            VStack(alignment: .leading, spacing: 4) {
                Text("Selected Text:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(selectedText)
                    .font(.system(size: 12))
                    .padding(8)
                    .background(.gray.opacity(0.1))
                    .cornerRadius(6)
                    .lineLimit(3)
            }
            
            if showingResult {
                // Show processed result
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Result:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        if let operation = currentOperation {
                            Text("(\(operation.displayName))")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                        
                        Spacer()
                        
                        Button("Copy") {
                            copyToClipboard(processedText)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    
                    Text(processedText)
                        .font(.system(size: 12))
                        .padding(8)
                        .background(.blue.opacity(0.1))
                        .cornerRadius(6)
                        .textSelection(.enabled)
                }
                
                HStack {
                    Button("Try Another") {
                        showingResult = false
                        currentOperation = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                    Spacer()
                    
                    Button("Replace Text") {
                        replaceSelectedText(with: processedText)
                        dismissTooltip()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                
            } else {
                // Show operation buttons
                if isProcessing {
                    VStack {
                        ProgressView()
                            .controlSize(.small)
                        Text("Processing...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                } else {
                    VStack(spacing: 8) {
                        Text("Choose an action:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                            ForEach(APIClient.TextOperation.allCases, id: \.self) { operation in
                                OperationButton(
                                    operation: operation,
                                    isEnabled: !isProcessing
                                ) {
                                    await processText(with: operation)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .frame(width: 300)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
        .onAppear {
            // Detect current application capabilities
            currentAppCapability = applicationDetector.detectCurrentApplicationCapabilities()
        }
    }
    
    private func processText(with operation: APIClient.TextOperation) async {
        guard !isProcessing else { return }
        
        isProcessing = true
        currentOperation = operation
        
        do {
            let result = try await apiClient.processText(selectedText, operation: operation)
            
            await MainActor.run {
                processedText = result.processedText
                showingResult = true
                isProcessing = false
            }
            
        } catch {
            await MainActor.run {
                processedText = "Error: \(error.localizedDescription)"
                showingResult = true
                isProcessing = false
            }
        }
    }
    
    private func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        // Show brief feedback
        // Could implement a toast notification here
    }
    
    private func replaceSelectedText(with newText: String) {
        Task {
            let result = await textReplacementEngine.replaceSelectedText(with: newText)
            
            await MainActor.run {
                self.replacementResult = result
                
                if result.success {
                    // Post success notification
                    NotificationCenter.default.post(
                        name: .textReplacementSuccess,
                        object: nil,
                        userInfo: [
                            "originalText": result.originalText,
                            "processedText": result.newText,
                            "operation": self.currentOperation?.rawValue ?? "unknown",
                            "strategy": result.strategy,
                            "timestamp": result.timestamp
                        ]
                    )
                    
                    // Show success feedback briefly, then dismiss
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self.dismissTooltip()
                    }
                    
                } else {
                    // Show error feedback
                    // For SwiftUI, we could add an alert or banner here
                    print("❌ Text replacement failed: \(result.error ?? "Unknown error")")
                    
                    // Fallback to clipboard copy
                    copyToClipboard(newText)
                    
                    NotificationCenter.default.post(
                        name: .textReplacementFailed,
                        object: nil,
                        userInfo: [
                            "error": result.error ?? "Unknown error",
                            "strategy": result.strategy,
                            "originalText": self.selectedText,
                            "processedText": newText,
                            "operation": self.currentOperation?.rawValue ?? "unknown"
                        ]
                    )
                }
            }
        }
    }
    
    private func dismissTooltip() {
        NotificationCenter.default.post(name: .dismissTooltip, object: nil)
    }
}

struct OperationButton: View {
    let operation: APIClient.TextOperation
    let isEnabled: Bool
    let action: () async -> Void
    
    var body: some View {
        Button(action: {
            Task {
                await action()
            }
        }) {
            VStack(spacing: 4) {
                Image(systemName: operation.systemImage)
                    .font(.system(size: 16))
                
                Text(operation.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(isEnabled ? .blue.opacity(0.1) : .gray.opacity(0.1))
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.6)
    }
}

// MARK: - Tooltip Window

/// Legacy borderless window used by the SwiftUI `TooltipView` path.
/// Kept distinct from `TooltipWindow` in `TooltipViewController.swift`.
class SimpleTooltipWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    
    init(contentView: NSView, at point: NSPoint) {
        super.init(
            contentRect: NSRect(origin: point, size: contentView.frame.size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        self.contentView = contentView
        self.backgroundColor = .clear
        self.hasShadow = true
        self.level = .floating
        self.isOpaque = false
        
        // Position near cursor but avoid screen edges
        var frame = self.frame
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect.zero
        
        // Adjust position if too close to edges
        if frame.maxX > screenFrame.maxX - 20 {
            frame.origin.x = screenFrame.maxX - frame.width - 20
        }
        if frame.maxY > screenFrame.maxY - 20 {
            frame.origin.y = screenFrame.maxY - frame.height - 20
        }
        if frame.minX < screenFrame.minX + 20 {
            frame.origin.x = screenFrame.minX + 20
        }
        if frame.minY < screenFrame.minY + 20 {
            frame.origin.y = screenFrame.minY + 20
        }
        
        self.setFrame(frame, display: true)
    }
    
    override func awakeFromNib() {
        super.awakeFromNib()
        self.makeKeyAndOrderFront(nil)
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let textProcessed = Notification.Name("QuillQuipTextProcessed")
    static let dismissTooltip = Notification.Name("QuillQuipDismissTooltip")
    static let showTooltip = Notification.Name("QuillQuipShowTooltip")
}
