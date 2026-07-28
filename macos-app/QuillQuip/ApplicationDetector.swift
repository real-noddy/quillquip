//
//  ApplicationDetector.swift
//  QuillQuip
//
//  Phase 5: Application detection and capability assessment for optimal text replacement
//

import Foundation
import AppKit

// MARK: - Application Types

enum ApplicationType: String, CaseIterable {
    case textEditor = "text_editor"           // TextEdit, Pages, Word
    case webBrowser = "web_browser"          // Safari, Chrome, Firefox  
    case codeEditor = "code_editor"          // Xcode, VS Code, Sublime
    case messagingApp = "messaging_app"      // Messages, Slack, Discord
    case terminal = "terminal"               // Terminal, iTerm
    case emailClient = "email_client"        // Mail, Outlook
    case noteApp = "note_app"               // Notes, Bear, Obsidian
    case officeApp = "office_app"           // Keynote, Numbers, PowerPoint
    case designApp = "design_app"           // Figma, Sketch, Adobe
    case generic = "generic"                 // Fallback for unknown apps
    
    var displayName: String {
        switch self {
        case .textEditor: return "Text Editor"
        case .webBrowser: return "Web Browser"
        case .codeEditor: return "Code Editor"
        case .messagingApp: return "Messaging App"
        case .terminal: return "Terminal"
        case .emailClient: return "Email Client"
        case .noteApp: return "Note App"
        case .officeApp: return "Office App"
        case .designApp: return "Design App"
        case .generic: return "Generic App"
        }
    }
    
    var preferredStrategies: [String] {
        switch self {
        case .textEditor:
            return ["Accessibility API", "Pasteboard Simulation", "Keyboard Simulation"]
        case .webBrowser:
            return ["Pasteboard Simulation", "Keyboard Simulation", "Accessibility API"]
        case .codeEditor:
            return ["Accessibility API", "Pasteboard Simulation", "Keyboard Simulation"]
        case .messagingApp:
            return ["Pasteboard Simulation", "Keyboard Simulation", "Accessibility API"]
        case .terminal:
            return ["Keyboard Simulation", "Pasteboard Simulation"]
        case .emailClient:
            return ["Accessibility API", "Pasteboard Simulation", "Keyboard Simulation"]
        case .noteApp:
            return ["Accessibility API", "Pasteboard Simulation", "Keyboard Simulation"]
        case .officeApp:
            return ["Pasteboard Simulation", "Accessibility API", "Keyboard Simulation"]
        case .designApp:
            return ["Pasteboard Simulation", "Keyboard Simulation"]
        case .generic:
            return ["Pasteboard Simulation", "Accessibility API", "Keyboard Simulation"]
        }
    }
    
    var supportedFeatures: Set<ApplicationFeature> {
        switch self {
        case .textEditor:
            return [.richText, .formatting, .multipleUndos, .dragDrop]
        case .webBrowser:
            return [.webForms, .richText, .multipleFrames]
        case .codeEditor:
            return [.syntaxHighlighting, .multipleUndos, .tabCompletion, .dragDrop]
        case .messagingApp:
            return [.realTimeText, .multipleWindows, .formatting]
        case .terminal:
            return [.commandHistory, .specialKeys]
        case .emailClient:
            return [.richText, .formatting, .multipleUndos, .attachments]
        case .noteApp:
            return [.richText, .formatting, .multipleUndos, .dragDrop]
        case .officeApp:
            return [.richText, .formatting, .multipleUndos, .specialFormatting]
        case .designApp:
            return [.dragDrop, .specialFormatting, .multipleWindows]
        case .generic:
            return []
        }
    }
}

enum ApplicationFeature: String, CaseIterable {
    case richText = "rich_text"
    case formatting = "formatting"
    case syntaxHighlighting = "syntax_highlighting"
    case multipleUndos = "multiple_undos"
    case tabCompletion = "tab_completion"
    case commandHistory = "command_history"
    case specialKeys = "special_keys"
    case webForms = "web_forms"
    case multipleFrames = "multiple_frames"
    case realTimeText = "real_time_text"
    case multipleWindows = "multiple_windows"
    case dragDrop = "drag_drop"
    case attachments = "attachments"
    case specialFormatting = "special_formatting"
}

// MARK: - Application Capability

struct ApplicationCapability {
    let type: ApplicationType
    let bundleIdentifier: String
    let name: String
    let version: String?
    let features: Set<ApplicationFeature>
    let preferredStrategies: [String]
    let specialHandling: [String: Any]
    let confidence: Double // 0.0 to 1.0
    
    var isWellSupported: Bool {
        return confidence >= 0.8
    }
    
    var hasRichTextSupport: Bool {
        return features.contains(.richText)
    }
    
    var requiresSpecialHandling: Bool {
        return !specialHandling.isEmpty
    }
}

// MARK: - Application Detector

class ApplicationDetector: ObservableObject {
    
    // MARK: - Properties
    
    @Published var detectedApplications: [String: ApplicationCapability] = [:]
    @Published var currentApplication: ApplicationCapability?
    
    private let knownApplications: [String: ApplicationType] = [
        // Text Editors
        "com.apple.TextEdit": .textEditor,
        "com.apple.Pages": .textEditor,
        "com.microsoft.Word": .textEditor,
        "com.google.GoogleDocs": .textEditor,
        "com.notion.id": .textEditor,
        
        // Web Browsers
        "com.apple.Safari": .webBrowser,
        "com.google.Chrome": .webBrowser,
        "org.mozilla.firefox": .webBrowser,
        "com.microsoft.edgemac": .webBrowser,
        "com.operasoftware.Opera": .webBrowser,
        
        // Code Editors
        "com.apple.dt.Xcode": .codeEditor,
        "com.microsoft.VSCode": .codeEditor,
        "com.sublimetext.4": .codeEditor,
        "com.jetbrains.intellij": .codeEditor,
        "com.github.atom": .codeEditor,
        "com.torusknot.SourceTree": .codeEditor,
        "com.cursor.Cursor": .codeEditor,
        
        // Messaging Apps
        "com.apple.MobileSMS": .messagingApp,
        "com.tinyspeck.slackmacgap": .messagingApp,
        "com.hnc.Discord": .messagingApp,
        "us.zoom.xos": .messagingApp,
        "com.microsoft.teams": .messagingApp,
        "com.skype.skype": .messagingApp,
        
        // Terminal
        "com.apple.Terminal": .terminal,
        "com.googlecode.iterm2": .terminal,
        "com.hyper.Hyper": .terminal,
        "co.zeit.hyper": .terminal,
        
        // Email Clients
        "com.apple.mail": .emailClient,
        "com.microsoft.Outlook": .emailClient,
        "com.freron.MailMate": .emailClient,
        "com.postbox-inc.postboxexpress": .emailClient,
        
        // Note Apps
        "com.apple.Notes": .noteApp,
        "net.shinyfrog.bear": .noteApp,
        "md.obsidian": .noteApp,
        "com.logseq.logseq": .noteApp,
        "com.dayoneapp.dayone": .noteApp,
        "com.literatureandlatte.scrivener3": .noteApp,
        
        // Office Apps
        "com.apple.iWork.Keynote": .officeApp,
        "com.apple.iWork.Numbers": .officeApp,
        "com.microsoft.Powerpoint": .officeApp,
        "com.microsoft.Excel": .officeApp,
        
        // Design Apps
        "com.figma.Desktop": .designApp,
        "com.bohemiancoding.sketch3": .designApp,
        "com.adobe.photoshop": .designApp,
        "com.adobe.illustrator": .designApp
    ]
    
    private let specialHandling: [String: [String: Any]] = [
        "com.apple.Safari": [
            "web_context": true,
            "multiple_frames": true,
            "delay_after_paste": 200
        ],
        "com.google.Chrome": [
            "web_context": true,
            "multiple_frames": true,
            "delay_after_paste": 200
        ],
        "com.apple.dt.Xcode": [
            "syntax_aware": true,
            "preserve_indentation": true,
            "delay_after_paste": 100
        ],
        "com.apple.Terminal": [
            "command_mode": true,
            "escape_sequences": true,
            "no_rich_text": true
        ],
        "com.microsoft.Word": [
            "rich_formatting": true,
            "track_changes": true,
            "delay_after_paste": 150
        ]
    ]
    
    // MARK: - Public Methods
    
    /// Detect capabilities for a given application
    func detectCapabilities(for application: NSRunningApplication) -> ApplicationCapability {
        let bundleId = application.bundleIdentifier ?? "unknown"
        
        // Check cache first
        if let cached = detectedApplications[bundleId] {
            return cached
        }
        
        // Detect application type
        let appType = knownApplications[bundleId] ?? detectTypeFromName(application.localizedName)
        
        // Get version if available
        let version = getApplicationVersion(application)
        
        // Build capability
        let capability = ApplicationCapability(
            type: appType,
            bundleIdentifier: bundleId,
            name: application.localizedName ?? "Unknown",
            version: version,
            features: appType.supportedFeatures,
            preferredStrategies: appType.preferredStrategies,
            specialHandling: specialHandling[bundleId] ?? [:],
            confidence: knownApplications[bundleId] != nil ? 1.0 : 0.6
        )
        
        // Cache the result
        detectedApplications[bundleId] = capability
        
        return capability
    }
    
    /// Detect capabilities for the currently focused application
    func detectCurrentApplicationCapabilities() -> ApplicationCapability? {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        
        let capability = detectCapabilities(for: frontmostApp)
        currentApplication = capability
        
        return capability
    }
    
    /// Get the best replacement strategy for a given application
    func getBestReplacementStrategy(for application: NSRunningApplication) -> String? {
        let capability = detectCapabilities(for: application)
        return capability.preferredStrategies.first
    }
    
    /// Check if an application supports a specific feature
    func applicationSupports(_ feature: ApplicationFeature, bundleId: String) -> Bool {
        guard let capability = detectedApplications[bundleId] else {
            // Fallback detection
            let appType = knownApplications[bundleId] ?? .generic
            return appType.supportedFeatures.contains(feature)
        }
        
        return capability.features.contains(feature)
    }
    
    /// Get special handling requirements for an application
    func getSpecialHandling(for bundleId: String) -> [String: Any] {
        return specialHandling[bundleId] ?? [:]
    }
    
    /// Check if text replacement is recommended for this application
    func isTextReplacementRecommended(for application: NSRunningApplication) -> Bool {
        let capability = detectCapabilities(for: application)
        
        // Don't recommend for certain app types or low confidence
        guard capability.confidence >= 0.5 else { return false }
        
        // Special cases where text replacement might be problematic
        let problematicTypes: Set<ApplicationType> = [.terminal, .designApp]
        return !problematicTypes.contains(capability.type)
    }
    
    /// Get compatibility score for text replacement in this application
    func getCompatibilityScore(for application: NSRunningApplication) -> Double {
        let capability = detectCapabilities(for: application)
        
        var score = capability.confidence
        
        // Boost score for well-supported applications
        switch capability.type {
        case .textEditor, .noteApp, .emailClient:
            score += 0.2
        case .codeEditor, .messagingApp:
            score += 0.1
        case .webBrowser, .officeApp:
            score += 0.0
        case .terminal, .designApp:
            score -= 0.2
        case .generic:
            score -= 0.1
        }
        
        // Cap at 1.0
        return min(score, 1.0)
    }
    
    // MARK: - Private Methods
    
    private func detectTypeFromName(_ name: String?) -> ApplicationType {
        guard let name = name?.lowercased() else { return .generic }
        
        // Simple name-based detection as fallback
        if name.contains("editor") || name.contains("text") || name.contains("write") {
            return .textEditor
        } else if name.contains("browser") || name.contains("safari") || name.contains("chrome") || name.contains("firefox") {
            return .webBrowser
        } else if name.contains("code") || name.contains("develop") || name.contains("xcode") {
            return .codeEditor
        } else if name.contains("message") || name.contains("chat") || name.contains("slack") || name.contains("discord") {
            return .messagingApp
        } else if name.contains("terminal") || name.contains("iterm") {
            return .terminal
        } else if name.contains("mail") || name.contains("outlook") {
            return .emailClient
        } else if name.contains("note") || name.contains("bear") || name.contains("obsidian") {
            return .noteApp
        } else if name.contains("keynote") || name.contains("powerpoint") || name.contains("excel") || name.contains("numbers") {
            return .officeApp
        } else if name.contains("figma") || name.contains("sketch") || name.contains("adobe") || name.contains("photoshop") {
            return .designApp
        }
        
        return .generic
    }
    
    private func getApplicationVersion(_ application: NSRunningApplication) -> String? {
        guard let bundleUrl = application.bundleURL else { return nil }
        
        guard let bundle = Bundle(url: bundleUrl),
              let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return nil
        }
        
        return version
    }
    
    // MARK: - Debug and Testing Methods
    
    func getAllKnownApplications() -> [String: ApplicationType] {
        return knownApplications
    }
    
    func getDetectionStats() -> [String: Any] {
        return [
            "total_known_apps": knownApplications.count,
            "detected_apps": detectedApplications.count,
            "current_app": currentApplication?.name ?? "None",
            "app_types": ApplicationType.allCases.map { $0.rawValue },
            "supported_features": ApplicationFeature.allCases.map { $0.rawValue }
        ]
    }
    
    func testApplicationDetection() {
        print("🔍 Testing Application Detection:")
        print("Known applications: \(knownApplications.count)")
        
        // Test with current frontmost application
        if let current = detectCurrentApplicationCapabilities() {
            print("Current app: \(current.name) (\(current.type.displayName))")
            print("Confidence: \(current.confidence)")
            print("Features: \(current.features.map { $0.rawValue })")
            print("Preferred strategies: \(current.preferredStrategies)")
            
            if current.requiresSpecialHandling {
                print("Special handling: \(current.specialHandling)")
            }
        }
    }
    
    func clearCache() {
        detectedApplications.removeAll()
        currentApplication = nil
    }
}
