//
//  ErrorHandling.swift
//  QuillQuip
//
//  Phase 6: Comprehensive error handling and user guidance system
//

import SwiftUI
import Foundation

// MARK: - QuillQuip Error Types

enum QuillQuipError: LocalizedError, Identifiable {
    case accessibilityPermissionDenied
    case backendConnectionFailed(String)
    case textProcessingFailed(String)
    case textReplacementFailed(String)
    case invalidConfiguration(String)
    case networkTimeout
    case modelNotLoaded
    case textTooLong(Int, Int)
    case textTooShort(Int, Int)
    case unsupportedOperation
    case systemResourcesLow
    case unknownError(String)
    
    var id: String {
        switch self {
        case .accessibilityPermissionDenied: return "accessibility_denied"
        case .backendConnectionFailed: return "backend_connection_failed"
        case .textProcessingFailed: return "text_processing_failed"
        case .textReplacementFailed: return "text_replacement_failed"
        case .invalidConfiguration: return "invalid_configuration"
        case .networkTimeout: return "network_timeout"
        case .modelNotLoaded: return "model_not_loaded"
        case .textTooLong: return "text_too_long"
        case .textTooShort: return "text_too_short"
        case .unsupportedOperation: return "unsupported_operation"
        case .systemResourcesLow: return "system_resources_low"
        case .unknownError: return "unknown_error"
        }
    }
    
    var errorDescription: String? {
        switch self {
        case .accessibilityPermissionDenied:
            return "Accessibility Permission Required"
        case .backendConnectionFailed(let details):
            return "Cannot Connect to QuillQuip Backend\n\(details)"
        case .textProcessingFailed(let reason):
            return "Text Processing Failed\n\(reason)"
        case .textReplacementFailed(let reason):
            return "Text Replacement Failed\n\(reason)"
        case .invalidConfiguration(let details):
            return "Invalid Configuration\n\(details)"
        case .networkTimeout:
            return "Request Timed Out"
        case .modelNotLoaded:
            return "AI Model Not Ready"
        case .textTooLong(let current, let max):
            return "Text Too Long\nCurrent: \(current) characters, Maximum: \(max)"
        case .textTooShort(let current, let min):
            return "Text Too Short\nCurrent: \(current) characters, Minimum: \(min)"
        case .unsupportedOperation:
            return "Operation Not Supported"
        case .systemResourcesLow:
            return "System Resources Low"
        case .unknownError(let details):
            return "Unknown Error\n\(details)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .accessibilityPermissionDenied:
            return "QuillQuip needs accessibility permissions to detect text selection across applications. Please enable accessibility permissions in System Preferences > Security & Privacy > Privacy > Accessibility."
        case .backendConnectionFailed:
            return "The QuillQuip backend service is not running or cannot be reached. Please check that the backend is started and running on the correct port."
        case .textProcessingFailed:
            return "The AI model encountered an error while processing your text. This might be a temporary issue. Try again, or try with different text."
        case .textReplacementFailed:
            return "QuillQuip couldn't replace the text in the current application. The text has been copied to your clipboard instead. Try pasting it manually with Cmd+V."
        case .invalidConfiguration:
            return "There's an issue with your QuillQuip configuration. Please check your settings or reset to defaults."
        case .networkTimeout:
            return "The request took too long to complete. Try increasing the timeout in Preferences > AI Settings, or check if the backend is overloaded."
        case .modelNotLoaded:
            return "The AI model is still loading. Please wait a moment and try again. Large models can take up to 60 seconds to load."
        case .textTooLong:
            return "The selected text is too long for processing. Try selecting a smaller portion of text or increase the limit in Preferences > AI Settings."
        case .textTooShort:
            return "The selected text is too short for meaningful processing. Try selecting more text (at least a few words)."
        case .unsupportedOperation:
            return "This operation is not available for the current text or application. Try a different operation or different text."
        case .systemResourcesLow:
            return "Your Mac is running low on memory or CPU resources. Close some applications or restart QuillQuip to free up resources."
        case .unknownError:
            return "An unexpected error occurred. Try restarting QuillQuip or contact support if the problem persists."
        }
    }
    
    var actionButtons: [ErrorAction] {
        switch self {
        case .accessibilityPermissionDenied:
            return [
                ErrorAction(title: "Open System Preferences", style: .primary) {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                },
                ErrorAction(title: "Try Again", style: .secondary) {
                    AccessibilityManager().checkPermissions()
                }
            ]
            
        case .backendConnectionFailed:
            return [
                ErrorAction(title: "Check Backend", style: .primary) {
                    Task {
                        _ = await APIClient.shared.checkHealth()
                    }
                },
                ErrorAction(title: "Open Preferences", style: .secondary) {
                    UserGuidance.shared.openPreferences()
                }
            ]
            
        case .textProcessingFailed:
            return [
                ErrorAction(title: "Try Again", style: .primary) {
                    // Retry logic would be handled by the calling code
                },
                ErrorAction(title: "Report Issue", style: .secondary) {
                    UserGuidance.shared.reportIssue()
                }
            ]
            
        case .textReplacementFailed:
            return [
                ErrorAction(title: "Copy to Clipboard", style: .primary) {
                    // This would be handled by the calling code
                },
                ErrorAction(title: "Learn More", style: .secondary) {
                    UserGuidance.shared.showTroubleshooting()
                }
            ]
            
        case .invalidConfiguration:
            return [
                ErrorAction(title: "Reset Settings", style: .primary) {
                    QuillQuipSettings.shared.resetToDefaults()
                },
                ErrorAction(title: "Open Preferences", style: .secondary) {
                    UserGuidance.shared.openPreferences()
                }
            ]
            
        case .networkTimeout:
            return [
                ErrorAction(title: "Increase Timeout", style: .primary) {
                    UserGuidance.shared.openAISettings()
                },
                ErrorAction(title: "Try Again", style: .secondary) {
                    // Retry logic
                }
            ]
            
        case .modelNotLoaded:
            return [
                ErrorAction(title: "Wait and Retry", style: .primary) {
                    Task {
                        try await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
                        _ = await APIClient.shared.checkHealth()
                    }
                },
                ErrorAction(title: "Check Status", style: .secondary) {
                    UserGuidance.shared.showModelStatus()
                }
            ]
            
        case .textTooLong, .textTooShort:
            return [
                ErrorAction(title: "Adjust Limits", style: .primary) {
                    UserGuidance.shared.openAISettings()
                },
                ErrorAction(title: "Learn More", style: .secondary) {
                    UserGuidance.shared.showTextLimitsHelp()
                }
            ]
            
        case .systemResourcesLow:
            return [
                ErrorAction(title: "Free Memory", style: .primary) {
                    UserGuidance.shared.showMemoryTips()
                },
                ErrorAction(title: "Restart QuillQuip", style: .secondary) {
                    UserGuidance.shared.restartApp()
                }
            ]
            
        default:
            return [
                ErrorAction(title: "Try Again", style: .primary) {
                    // Generic retry
                },
                ErrorAction(title: "Report Issue", style: .secondary) {
                    UserGuidance.shared.reportIssue()
                }
            ]
        }
    }
    
    var severity: ErrorSeverity {
        switch self {
        case .accessibilityPermissionDenied, .backendConnectionFailed, .modelNotLoaded:
            return .critical
        case .textProcessingFailed, .textReplacementFailed, .networkTimeout:
            return .high
        case .invalidConfiguration, .textTooLong, .textTooShort:
            return .medium
        case .unsupportedOperation, .systemResourcesLow:
            return .low
        case .unknownError:
            return .high
        }
    }
}

// MARK: - Supporting Types

enum ErrorSeverity {
    case critical, high, medium, low
    
    var color: Color {
        switch self {
        case .critical: return .red
        case .high: return .orange
        case .medium: return .yellow
        case .low: return .blue
        }
    }
    
    var icon: String {
        switch self {
        case .critical: return "exclamationmark.triangle.fill"
        case .high: return "exclamationmark.circle.fill"
        case .medium: return "info.circle.fill"
        case .low: return "lightbulb.fill"
        }
    }
}

struct ErrorAction {
    let title: String
    let style: ActionStyle
    let action: () -> Void
    
    enum ActionStyle {
        case primary, secondary, destructive
        
        var foregroundColor: Color {
            switch self {
            case .primary: return .primary
            case .secondary: return .secondary
            case .destructive: return .red
            }
        }
    }
}

// MARK: - Error Manager

class ErrorManager: ObservableObject {
    @Published var currentError: QuillQuipError?
    @Published var showingErrorAlert = false
    @Published var errorHistory: [ErrorLogEntry] = []
    
    static let shared = ErrorManager()
    
    private init() {
        loadErrorHistory()
    }
    
    func handleError(_ error: QuillQuipError, context: String = "") {
        // Log the error
        let logEntry = ErrorLogEntry(
            error: error,
            context: context,
            timestamp: Date()
        )
        errorHistory.insert(logEntry, at: 0)
        
        // Keep only recent errors
        if errorHistory.count > 50 {
            errorHistory = Array(errorHistory.prefix(50))
        }
        
        saveErrorHistory()
        
        // Show error to user
        DispatchQueue.main.async {
            self.currentError = error
            self.showingErrorAlert = true
        }
        
        // Log to console for debugging
        print("❌ QuillQuip Error [\(error.severity)]: \(error.errorDescription ?? "Unknown")")
        if !context.isEmpty {
            print("   Context: \(context)")
        }
        
        // Post notification for other components
        NotificationCenter.default.post(
            name: .quillQuipErrorOccurred,
            object: nil,
            userInfo: [
                "error": error,
                "context": context,
                "timestamp": Date()
            ]
        )
    }
    
    func clearCurrentError() {
        currentError = nil
        showingErrorAlert = false
    }
    
    func getRecentErrors(limit: Int = 10) -> [ErrorLogEntry] {
        return Array(errorHistory.prefix(limit))
    }
    
    func clearErrorHistory() {
        errorHistory.removeAll()
        saveErrorHistory()
    }
    
    private func saveErrorHistory() {
        // Save to UserDefaults (simplified version)
        do {
            let data = try JSONEncoder().encode(errorHistory)
            UserDefaults.standard.set(data, forKey: "QuillQuipErrorHistory")
        } catch {
            print("Failed to save error history: \(error)")
        }
    }
    
    private func loadErrorHistory() {
        guard let data = UserDefaults.standard.data(forKey: "QuillQuipErrorHistory") else { return }
        
        do {
            errorHistory = try JSONDecoder().decode([ErrorLogEntry].self, from: data)
        } catch {
            print("Failed to load error history: \(error)")
            errorHistory = []
        }
    }
}

// MARK: - Error Log Entry

struct ErrorLogEntry: Identifiable, Codable {
    let id: UUID
    let errorType: String
    let errorDescription: String
    let context: String
    let timestamp: Date
    
    init(error: QuillQuipError, context: String, timestamp: Date) {
        self.id = UUID()
        self.errorType = error.id
        self.errorDescription = error.errorDescription ?? "Unknown error"
        self.context = context
        self.timestamp = timestamp
    }
    
    var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: timestamp)
    }
}

// MARK: - User Guidance

class UserGuidance {
    static let shared = UserGuidance()
    
    private init() {}
    
    func openPreferences() {
        // This would be called from the app to open preferences
        NotificationCenter.default.post(name: .openPreferences, object: nil)
    }
    
    func openAISettings() {
        // Open preferences with AI settings tab selected
        NotificationCenter.default.post(
            name: .openPreferences,
            object: nil,
            userInfo: ["selectedTab": "aiSettings"]
        )
    }
    
    func showTroubleshooting() {
        // Show troubleshooting guide
        let url = URL(string: "https://github.com/real-noddy/quillquip/blob/main/docs/TROUBLESHOOTING.md")!
        NSWorkspace.shared.open(url)
    }
    
    func reportIssue() {
        // Open issue reporting
        let url = URL(string: "https://github.com/real-noddy/quillquip/issues/new")!
        NSWorkspace.shared.open(url)
    }
    
    func showModelStatus() {
        // Show model status in a window
        NotificationCenter.default.post(name: .showModelStatus, object: nil)
    }
    
    func showTextLimitsHelp() {
        // Show help about text limits
        let alert = NSAlert()
        alert.messageText = "Text Length Limits"
        alert.informativeText = """
        QuillQuip has text length limits to ensure optimal performance:
        
        • Minimum: 3 characters (for meaningful processing)
        • Maximum: 5,000 characters (to avoid memory issues)
        
        You can adjust these limits in Preferences > AI Settings.
        """
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Open Preferences")
        
        let response = alert.runModal()
        if response == .alertSecondButtonReturn {
            openAISettings()
        }
    }
    
    func showMemoryTips() {
        let alert = NSAlert()
        alert.messageText = "Memory Optimization Tips"
        alert.informativeText = """
        To improve QuillQuip performance:
        
        • Close unused applications
        • Restart QuillQuip if it's been running for a long time
        • Check Activity Monitor for memory-hungry processes
        • Consider upgrading your Mac's RAM if this happens frequently
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    
    func restartApp() {
        let alert = NSAlert()
        alert.messageText = "Restart QuillQuip"
        alert.informativeText = "Restarting QuillQuip can help free up memory and resolve temporary issues. Would you like to restart now?"
        alert.addButton(withTitle: "Restart")
        alert.addButton(withTitle: "Cancel")
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            NSApplication.shared.terminate(nil)
        }
    }
}

// MARK: - Error Alert View

struct ErrorAlertView: View {
    let error: QuillQuipError
    let onDismiss: () -> Void
    let onAction: ((ErrorAction) -> Void)?
    
    init(error: QuillQuipError, onDismiss: @escaping () -> Void, onAction: ((ErrorAction) -> Void)? = nil) {
        self.error = error
        self.onDismiss = onDismiss
        self.onAction = onAction
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Image(systemName: error.severity.icon)
                    .font(.title2)
                    .foregroundColor(error.severity.color)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(error.errorDescription ?? "Unknown Error")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    if let suggestion = error.recoverySuggestion {
                        Text(suggestion)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Spacer()
            }
            
            // Action buttons
            if !error.actionButtons.isEmpty {
                HStack {
                    ForEach(Array(error.actionButtons.enumerated()), id: \.offset) { index, action in
                        Group {
                            switch action.style {
                            case .primary:
                                Button(action.title) {
                                    if let onAction = onAction {
                                        onAction(action)
                                    } else {
                                        action.action()
                                    }
                                    onDismiss()
                                }
                                .buttonStyle(.borderedProminent)
                            case .secondary, .destructive:
                                Button(action.title) {
                                    if let onAction = onAction {
                                        onAction(action)
                                    } else {
                                        action.action()
                                    }
                                    onDismiss()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .foregroundColor(action.style.foregroundColor)
                        
                        if index < error.actionButtons.count - 1 {
                            Spacer()
                        }
                    }
                }
            }
            
            // Dismiss button
            HStack {
                Spacer()
                Button("Dismiss") {
                    onDismiss()
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: 400)
        .background(.regularMaterial)
        .cornerRadius(12)
        .shadow(radius: 10)
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let quillQuipErrorOccurred = Notification.Name("QuillQuipErrorOccurred")
    static let openPreferences = Notification.Name("QuillQuipOpenPreferences")
    static let showModelStatus = Notification.Name("QuillQuipShowModelStatus")
}
