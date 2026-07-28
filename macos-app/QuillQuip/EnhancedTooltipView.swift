//
//  EnhancedTooltipView.swift
//  QuillQuip
//
//  Phase 6: Enhanced tooltip with smooth animations and visual polish
//

import SwiftUI
import AppKit

struct EnhancedTooltipView: View {
    let selectedText: String
    @EnvironmentObject var apiClient: APIClient
    @EnvironmentObject var settings: QuillQuipSettings
    
    @State private var animationState: AnimationState = .appearing
    @State private var isProcessing = false
    @State private var processedText = ""
    @State private var currentOperation: APIClient.TextOperation?
    @State private var showingResult = false
    @State private var progress: Double = 0.0
    @State private var errorMessage: String?
    @State private var shakeError = false
    
    // Animation states
    @State private var scale: Double = 0.8
    @State private var opacity: Double = 0.0
    @State private var blur: Double = 10.0
    @State private var yOffset: Double = 20.0
    
    // Text Replacement
    @StateObject private var textReplacementEngine = TextReplacementEngine()
    @StateObject private var applicationDetector = ApplicationDetector()
    @State private var replacementResult: ReplacementResult?
    
    var body: some View {
        VStack(spacing: 0) {
            // Main content with animated container
            VStack(spacing: 16) {
                headerSection
                textPreviewSection
                
                if showingResult {
                    resultSection
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            )
                        )
                } else {
                    operationButtonsSection
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .leading).combined(with: .opacity),
                                removal: .move(edge: .trailing).combined(with: .opacity)
                            )
                        )
                }
                
                if isProcessing {
                    processingSection
                        .transition(.opacity.combined(with: .scale))
                }
                
                if let error = errorMessage {
                    errorSection(error)
                        .transition(.opacity.combined(with: .scale))
                }
            }
            .padding(20)
            .background(backgroundMaterial)
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
            .scaleEffect(scale)
            .opacity(opacity)
            .blur(radius: blur)
            .offset(y: yOffset)
            .shake(isActive: $shakeError)
        }
        .frame(width: 320)
        .onAppear {
            appearAnimation()
        }
        .onDisappear {
            disappearAnimation()
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        HStack {
            HStack(spacing: 8) {
                AnimatedStatusIndicator(
                    status: apiClient.isConnected ? .connected : .disconnected,
                    size: 16
                )
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("QuillQuip")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Text(statusText)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .animation(.easeInOut(duration: 0.3), value: statusText)
                }
            }
            
            Spacer()
            
            SpringyButton {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(.secondary)
            } action: {
                dismissTooltip()
            }
        }
    }
    
    // MARK: - Text Preview Section
    
    private var textPreviewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Selected Text:")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(selectedText.count) chars")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.gray.opacity(0.1))
                    .cornerRadius(4)
            }
            
            ScrollView {
                Text(selectedText)
                    .font(.system(size: 12))
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 60)
            .padding(12)
            .background(.gray.opacity(0.08))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.gray.opacity(0.2), lineWidth: 1)
            )
        }
    }
    
    // MARK: - Operation Buttons Section
    
    private var operationButtonsSection: some View {
        VStack(spacing: 12) {
            Text("Choose an action:")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                ForEach(APIClient.TextOperation.allCases, id: \.self) { operation in
                    EnhancedOperationButton(
                        operation: operation,
                        isEnabled: !isProcessing && apiClient.isConnected,
                        showShortcuts: settings.showKeyboardShortcuts
                    ) {
                        Task {
                            await processText(with: operation)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Result Section
    
    private var resultSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Result:")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    if let operation = currentOperation {
                        Text(operation.displayName)
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                }
                
                Spacer()
                
                SpringyButton {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                        Text("Copy")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(6)
                } action: {
                    copyToClipboard(processedText)
                }
            }
            
            ScrollView {
                Text(processedText)
                    .font(.system(size: 12))
                    .lineLimit(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 80)
            .padding(12)
            .background(.blue.opacity(0.05))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.blue.opacity(0.2), lineWidth: 1)
            )
            
            HStack(spacing: 8) {
                SpringyButton {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption)
                        Text("Try Another")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.gray.opacity(0.1))
                    .foregroundColor(.primary)
                    .cornerRadius(8)
                } action: {
                    withAnimation(AnimationConfig.smooth) {
                        showingResult = false
                        currentOperation = nil
                        processedText = ""
                        errorMessage = nil
                    }
                }
                
                Spacer()
                
                SpringyButton {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                        Text("Replace Text")
                            .font(.caption2)
                            .fontWeight(.bold)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                } action: {
                    replaceSelectedText(with: processedText)
                }
            }
        }
    }
    
    // MARK: - Processing Section
    
    private var processingSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                LoadingPulse(size: 12)
                
                Text("Processing with AI...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if let operation = currentOperation {
                    Text(operation.estimatedTime)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            AnimatedProgressView(progress: progress, showPercentage: false)
                .frame(height: 20)
        }
        .padding(12)
        .background(.blue.opacity(0.05))
        .cornerRadius(8)
    }
    
    // MARK: - Error Section
    
    private func errorSection(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundColor(.orange)
            
            Text(message)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            Spacer()
            
            SpringyButton {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            } action: {
                withAnimation(AnimationConfig.smooth) {
                    errorMessage = nil
                }
            }
        }
        .padding(8)
        .background(.orange.opacity(0.1))
        .cornerRadius(6)
    }
    
    // MARK: - Background Material
    
    private var backgroundMaterial: some View {
        BlurEffect(material: .hudWindow, blendingMode: .behindWindow)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.3), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
    
    // MARK: - Computed Properties
    
    private var statusText: String {
        if isProcessing {
            return "Processing..."
        } else if !apiClient.isConnected {
            return "Backend offline"
        } else if showingResult {
            return "Ready to apply"
        } else {
            return "Ready"
        }
    }
    
    // MARK: - Animation Methods
    
    private func appearAnimation() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            scale = 1.0
            opacity = 1.0
            blur = 0.0
            yOffset = 0.0
        }
    }
    
    private func disappearAnimation() {
        withAnimation(AnimationConfig.smooth) {
            scale = 0.9
            opacity = 0.0
            blur = 5.0
            yOffset = 10.0
        }
    }
    
    private func startProgressAnimation() {
        progress = 0.0
        withAnimation(.linear(duration: 3.0)) {
            progress = 0.9
        }
    }
    
    private func completeProgressAnimation() {
        withAnimation(AnimationConfig.snappy) {
            progress = 1.0
        }
    }
    
    // MARK: - Action Methods
    
    private func processText(with operation: APIClient.TextOperation) async {
        guard !isProcessing else { return }
        
        await MainActor.run {
            isProcessing = true
            currentOperation = operation
            errorMessage = nil
            startProgressAnimation()
        }
        
        do {
            let result = try await apiClient.processText(selectedText, operation: operation)
            
            await MainActor.run {
                processedText = result.processedText
                completeProgressAnimation()
                
                // Delay to show completion, then show result
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    withAnimation(AnimationConfig.smooth) {
                        showingResult = true
                        isProcessing = false
                    }
                }
            }
            
        } catch {
            await MainActor.run {
                errorMessage = "Processing failed: \(error.localizedDescription)"
                isProcessing = false
                shakeError = true
                
                HapticFeedback.shared.error()
            }
        }
    }
    
    private func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        HapticFeedback.shared.success()
        
        // Brief visual feedback
        withAnimation(AnimationConfig.bouncy) {
            // Could add a checkmark animation here
        }
    }
    
    private func replaceSelectedText(with newText: String) {
        Task {
            let result = await textReplacementEngine.replaceSelectedText(with: newText)
            
            await MainActor.run {
                replacementResult = result
                
                if result.success {
                    HapticFeedback.shared.success()
                    
                    // Success animation and dismiss
                    withAnimation(AnimationConfig.bouncy) {
                        scale = 1.1
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        dismissTooltip()
                    }
                } else {
                    HapticFeedback.shared.error()
                    errorMessage = "Replacement failed: \(result.error ?? "Unknown error")"
                    shakeError = true
                    
                    // Fallback to clipboard
                    copyToClipboard(newText)
                }
            }
        }
    }
    
    private func dismissTooltip() {
        disappearAnimation()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + AnimationConfig.standardDuration) {
            NotificationCenter.default.post(name: .dismissTooltip, object: nil)
        }
    }
}

// MARK: - Enhanced Operation Button

struct EnhancedOperationButton: View {
    let operation: APIClient.TextOperation
    let isEnabled: Bool
    let showShortcuts: Bool
    let action: () async -> Void
    
    @State private var isHovered = false
    @State private var isPressed = false
    @State private var glowIntensity: Double = 0.0
    
    var body: some View {
        Button(action: {
            Task { await action() }
        }) {
            VStack(spacing: 6) {
                Image(systemName: operation.systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(buttonColor)
                    .scaleEffect(isPressed ? 0.9 : 1.0)
                
                Text(operation.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(buttonColor)
                
                if showShortcuts {
                    Text("⌘\(operation.rawValue.uppercased())")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .opacity(isHovered ? 1.0 : 0.6)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(backgroundView)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: isHovered ? 1.5 : 1.0)
            )
            .shadow(color: .blue.opacity(glowIntensity), radius: 8, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .onHover { hovering in
            withAnimation(AnimationConfig.snappy) {
                isHovered = hovering
                glowIntensity = hovering ? 0.3 : 0.0
            }
        }
        .pressEvents {
            withAnimation(AnimationConfig.buttonPress) {
                isPressed = true
            }
        } onRelease: {
            withAnimation(AnimationConfig.buttonPress) {
                isPressed = false
            }
        }
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .animation(AnimationConfig.snappy, value: isHovered)
    }
    
    private var buttonColor: Color {
        if !isEnabled {
            return .gray
        } else if isHovered {
            return .blue
        } else {
            return .primary
        }
    }
    
    private var backgroundView: some View {
        Group {
            if isEnabled && isHovered {
                LinearGradient(
                    colors: [.blue.opacity(0.1), .blue.opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                Color.gray.opacity(isEnabled ? 0.05 : 0.02)
            }
        }
    }
    
    private var borderColor: Color {
        if !isEnabled {
            return .gray.opacity(0.3)
        } else if isHovered {
            return .blue.opacity(0.5)
        } else {
            return .gray.opacity(0.2)
        }
    }
}

// MARK: - Enhanced Tooltip Window

class EnhancedTooltipWindow: NSWindow {
    // Keep the source editor focused so selection/paste still work.
    override var canBecomeKey: Bool { false }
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
        self.hasShadow = false // We'll handle shadows in SwiftUI
        self.level = .floating
        self.isOpaque = false
        self.ignoresMouseEvents = false
        self.hidesOnDeactivate = false
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        // Enhanced positioning with screen edge detection
        positionWindow(at: point)
        
        // Add subtle entrance animation
        self.alphaValue = 0.0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().alphaValue = 1.0
        }
    }
    
    private func positionWindow(at requestedPoint: NSPoint) {
        guard let screen = NSScreen.main else { return }
        
        let screenFrame = screen.visibleFrame
        var windowFrame = self.frame
        let margin: CGFloat = 20
        
        // Smart positioning algorithm
        var finalPoint = requestedPoint
        
        // Adjust for screen edges with smooth transitions
        if requestedPoint.x + windowFrame.width > screenFrame.maxX - margin {
            finalPoint.x = requestedPoint.x - windowFrame.width - 20
        }
        
        if requestedPoint.y - windowFrame.height < screenFrame.minY + margin {
            finalPoint.y = requestedPoint.y + 40 // Show below selection
        } else {
            finalPoint.y = requestedPoint.y - windowFrame.height - 10 // Show above selection
        }
        
        // Ensure window stays within screen bounds
        finalPoint.x = max(screenFrame.minX + margin, min(finalPoint.x, screenFrame.maxX - windowFrame.width - margin))
        finalPoint.y = max(screenFrame.minY + margin, min(finalPoint.y, screenFrame.maxY - windowFrame.height - margin))
        
        windowFrame.origin = finalPoint
        self.setFrame(windowFrame, display: true)
    }
    
    func animateOut(completion: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().alphaValue = 0.0
            self.animator().setFrame(
                self.frame.insetBy(dx: 10, dy: 10),
                display: true
            )
        }, completionHandler: completion)
    }
}
