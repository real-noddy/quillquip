//
//  AnimationSystem.swift
//  QuillQuip
//
//  Phase 6: Comprehensive animation and visual polish system
//

import SwiftUI
import AppKit
import Foundation

// MARK: - Animation Configuration

struct AnimationConfig {
    // Standard animation durations
    static let fastDuration: Double = 0.2
    static let standardDuration: Double = 0.3
    static let slowDuration: Double = 0.5
    static let verySlowDuration: Double = 0.8
    
    // Animation curves
    static let bouncy = Animation.interactiveSpring(response: 0.5, dampingFraction: 0.7, blendDuration: 0.3)
    static let smooth = Animation.easeInOut(duration: standardDuration)
    static let snappy = Animation.easeOut(duration: fastDuration)
    static let gentle = Animation.easeInOut(duration: slowDuration)
    
    // Specialized animations
    static let tooltip = Animation.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.2)
    static let buttonPress = Animation.easeInOut(duration: 0.1)
    static let windowAppear = Animation.easeOut(duration: 0.4)
    static let statusChange = Animation.easeInOut(duration: 0.25)
}

// MARK: - Animation States

enum AnimationState: Equatable {
    case idle
    case appearing
    case visible
    case processing
    case disappearing
    case error
    case success
}

// MARK: - Animated Components

// MARK: - Animated Button

struct AnimatedButton<Content: View>: View {
    let content: Content
    let action: () -> Void
    
    @State private var isPressed = false
    @State private var isHovered = false
    
    init(@ViewBuilder content: () -> Content, action: @escaping () -> Void) {
        self.content = content()
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            content
                .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
                .brightness(isHovered ? 0.1 : 0.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AnimationConfig.snappy) {
                isHovered = hovering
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
    }
}

// MARK: - Animated Status Indicator

struct AnimatedStatusIndicator: View {
    let status: StatusType
    let size: CGFloat
    
    @State private var pulseAnimation = false
    @State private var rotationAnimation = false
    
    enum StatusType {
        case connected
        case disconnected
        case processing
        case error
        case warning
        
        var color: Color {
            switch self {
            case .connected: return .green
            case .disconnected: return .red
            case .processing: return .blue
            case .error: return .red
            case .warning: return .orange
            }
        }
        
        var icon: String {
            switch self {
            case .connected: return "checkmark.circle.fill"
            case .disconnected: return "xmark.circle.fill"
            case .processing: return "gearshape.2.fill"
            case .error: return "exclamationmark.triangle.fill"
            case .warning: return "exclamationmark.circle.fill"
            }
        }
    }
    
    var body: some View {
        Image(systemName: status.icon)
            .font(.system(size: size))
            .foregroundColor(status.color)
            .scaleEffect(pulseAnimation ? 1.2 : 1.0)
            .rotationEffect(.degrees(rotationAnimation ? 360 : 0))
            .onAppear {
                startAnimations()
            }
            .onChange(of: status) { _ in
                startAnimations()
            }
    }
    
    private func startAnimations() {
        switch status {
        case .processing:
            withAnimation(Animation.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                rotationAnimation = true
            }
        case .connected, .error:
            withAnimation(AnimationConfig.bouncy) {
                pulseAnimation = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(AnimationConfig.smooth) {
                    pulseAnimation = false
                }
            }
        default:
            break
        }
    }
}

// MARK: - Animated Progress View

struct AnimatedProgressView: View {
    let progress: Double
    let showPercentage: Bool
    
    @State private var animatedProgress: Double = 0
    
    init(progress: Double, showPercentage: Bool = true) {
        self.progress = progress
        self.showPercentage = showPercentage
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Processing...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if showPercentage {
                    Text("\(Int(animatedProgress * 100))%")
                        .font(.caption)
                        .fontWeight(.medium)
                        .monospacedDigit()
                }
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.gray.opacity(0.2))
                    
                    // Progress fill
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [.blue, .blue.opacity(0.7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * animatedProgress)
                        .animation(AnimationConfig.smooth, value: animatedProgress)
                    
                    // Shimmer effect
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.3), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * animatedProgress)
                        .animation(
                            Animation.linear(duration: 1.5).repeatForever(autoreverses: false),
                            value: animatedProgress
                        )
                }
            }
            .frame(height: 6)
        }
        .onAppear {
            withAnimation(AnimationConfig.smooth.delay(0.1)) {
                animatedProgress = progress
            }
        }
        .onChange(of: progress) { newProgress in
            withAnimation(AnimationConfig.smooth) {
                animatedProgress = newProgress
            }
        }
    }
}

// MARK: - Animated Text Fade

struct AnimatedTextFade<Content: View>: View {
    let content: Content
    let trigger: AnyHashable
    
    @State private var opacity: Double = 1.0
    
    init(trigger: AnyHashable, @ViewBuilder content: () -> Content) {
        self.trigger = trigger
        self.content = content()
    }
    
    var body: some View {
        content
            .opacity(opacity)
            .animation(AnimationConfig.smooth, value: opacity)
            .onChange(of: trigger) { _ in
                withAnimation(AnimationConfig.snappy) {
                    opacity = 0.3
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + AnimationConfig.fastDuration) {
                    withAnimation(AnimationConfig.snappy) {
                        opacity = 1.0
                    }
                }
            }
    }
}

// MARK: - Animated Count Badge

struct AnimatedCountBadge: View {
    let count: Int
    let color: Color
    
    @State private var scale: Double = 1.0
    @State private var animatedCount: Int = 0
    
    init(count: Int, color: Color = .red) {
        self.count = count
        self.color = color
    }
    
    var body: some View {
        if animatedCount > 0 {
            Text("\(animatedCount)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(color)
                )
                .scaleEffect(scale)
                .transition(.scale.combined(with: .opacity))
        }
    }
    
    var body2: some View {
        Group {
            if animatedCount > 0 {
                badgeContent
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .onChange(of: count) { newCount in
            animateCountChange(to: newCount)
        }
        .onAppear {
            animatedCount = count
        }
    }
    
    private var badgeContent: some View {
        Text("\(animatedCount)")
            .font(.caption2)
            .fontWeight(.bold)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(color)
            )
            .scaleEffect(scale)
    }
    
    private func animateCountChange(to newCount: Int) {
        if newCount > animatedCount {
            // Bounce animation for increase
            withAnimation(AnimationConfig.bouncy) {
                scale = 1.3
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(AnimationConfig.bouncy) {
                    scale = 1.0
                    animatedCount = newCount
                }
            }
        } else {
            // Simple fade for decrease
            withAnimation(AnimationConfig.smooth) {
                animatedCount = newCount
            }
        }
    }
}

// MARK: - Window Management

/// Lightweight animation-state tracker (distinct from `QuillQuipWindowManager`).
class AnimationWindowManager: ObservableObject {
    @Published var windowStates: [String: WindowState] = [:]
    
    struct WindowState {
        var isVisible: Bool = false
        var frame: CGRect = .zero
        var animationState: AnimationState = .idle
        var lastInteraction: Date = Date()
    }
    
    func showWindow(identifier: String, at position: CGPoint = CGPoint(x: 0, y: 0)) {
        withAnimation(AnimationConfig.windowAppear) {
            windowStates[identifier] = WindowState(
                isVisible: true,
                frame: CGRect(origin: position, size: CGSize(width: 400, height: 300)),
                animationState: .appearing,
                lastInteraction: Date()
            )
        }
        
        // Update to visible state after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.windowStates[identifier]?.animationState = .visible
        }
    }
    
    func hideWindow(identifier: String) {
        withAnimation(AnimationConfig.smooth) {
            windowStates[identifier]?.animationState = .disappearing
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + AnimationConfig.standardDuration) {
            self.windowStates[identifier]?.isVisible = false
            self.windowStates[identifier]?.animationState = .idle
        }
    }
    
    func updateWindowFrame(identifier: String, frame: CGRect) {
        windowStates[identifier]?.frame = frame
        windowStates[identifier]?.lastInteraction = Date()
    }
}

// MARK: - Visual Effects

struct BlurEffect: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    init(material: NSVisualEffectView.Material = .hudWindow, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }
    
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

struct GradientBorder: ViewModifier {
    let colors: [Color]
    let lineWidth: CGFloat
    
    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        LinearGradient(
                            colors: colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: lineWidth
                    )
            )
    }
}

extension View {
    func gradientBorder(colors: [Color] = [.blue, .purple], lineWidth: CGFloat = 1) -> some View {
        modifier(GradientBorder(colors: colors, lineWidth: lineWidth))
    }
}

// MARK: - Haptic Feedback

class HapticFeedback {
    static let shared = HapticFeedback()
    
    private init() {}
    
    func impact(style: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(style, performanceTime: .now)
    }
    
    func success() {
        impact(style: .generic)
    }
    
    func error() {
        impact(style: .generic)
    }
    
    func selection() {
        impact(style: .generic)
    }
}

// MARK: - Animation Helpers

extension View {
    func pressEvents(onPress: @escaping () -> Void, onRelease: @escaping () -> Void) -> some View {
        modifier(PressEventsModifier(onPress: onPress, onRelease: onRelease))
    }
    
    func shimmer(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
    
    func shake(isActive: Binding<Bool>) -> some View {
        modifier(ShakeModifier(isActive: isActive))
    }
}

struct PressEventsModifier: ViewModifier {
    let onPress: () -> Void
    let onRelease: () -> Void
    
    @State private var isPressed = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .onTapGesture {
                // Handle tap
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            onPress()
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onRelease()
                    }
            )
    }
}

struct ShimmerModifier: ViewModifier {
    let isActive: Bool
    @State private var shimmerOffset: CGFloat = -1
    
    func body(content: Content) -> some View {
        content
            .overlay(
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.3), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .scaleEffect(x: 3, y: 1)
                    .offset(x: shimmerOffset * (NSScreen.main?.frame.width ?? 800))
                    .animation(
                        isActive ? Animation.linear(duration: 2).repeatForever(autoreverses: false) : .default,
                        value: shimmerOffset
                    )
            )
            .onAppear {
                if isActive {
                    shimmerOffset = 1
                }
            }
            .clipped()
    }
}

struct ShakeModifier: ViewModifier {
    @Binding var isActive: Bool
    @State private var offset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onChange(of: isActive) { active in
                if active {
                    startShaking()
                }
            }
    }
    
    private func startShaking() {
        withAnimation(.linear(duration: 0.1).repeatCount(6, autoreverses: true)) {
            offset = 5
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            offset = 0
            isActive = false
        }
    }
}

// MARK: - Loading States

struct LoadingPulse: View {
    let size: CGFloat
    @State private var opacity: Double = 0.3
    
    var body: some View {
        Circle()
            .fill(.gray)
            .frame(width: size, height: size)
            .opacity(opacity)
            .animation(
                Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                value: opacity
            )
            .onAppear {
                opacity = 1.0
            }
    }
}

struct SkeletonLoader: View {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    
    @State private var shimmerOffset: CGFloat = -1
    
    init(width: CGFloat = 100, height: CGFloat = 20, cornerRadius: CGFloat = 4) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }
    
    var body: some View {
        Rectangle()
            .fill(.gray.opacity(0.3))
            .frame(width: width, height: height)
            .cornerRadius(cornerRadius)
            .shimmer(isActive: true)
    }
}

// MARK: - Micro-interactions

struct SpringyButton<Content: View>: View {
    let content: Content
    let action: () -> Void
    
    @State private var scale: Double = 1.0
    @State private var rotation: Double = 0.0
    
    init(@ViewBuilder content: () -> Content, action: @escaping () -> Void) {
        self.content = content()
        self.action = action
    }
    
    var body: some View {
        Button(action: {
            performAction()
        }) {
            content
                .scaleEffect(scale)
                .rotationEffect(.degrees(rotation))
        }
        .buttonStyle(.plain)
    }
    
    private func performAction() {
        // Haptic feedback
        HapticFeedback.shared.selection()
        
        // Visual animation
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            scale = 0.9
            rotation = -2
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                scale = 1.0
                rotation = 0
            }
        }
        
        // Execute action
        action()
    }
}
