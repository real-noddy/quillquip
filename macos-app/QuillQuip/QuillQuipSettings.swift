//
//  QuillQuipSettings.swift
//  QuillQuip
//
//  Phase 6: Comprehensive configuration management and user preferences
//

import SwiftUI
import Foundation

// MARK: - Enums for Settings

enum TooltipPosition: String, CaseIterable, Codable {
    case nearCursor = "near_cursor"
    case fixedPosition = "fixed_position"
    case smartPositioning = "smart_positioning"
    
    var displayName: String {
        switch self {
        case .nearCursor: return "Near Cursor"
        case .fixedPosition: return "Fixed Position"
        case .smartPositioning: return "Smart Positioning"
        }
    }
    
    var description: String {
        switch self {
        case .nearCursor: return "Show tooltip close to text cursor"
        case .fixedPosition: return "Show tooltip at a fixed screen position"
        case .smartPositioning: return "Automatically position to avoid screen edges"
        }
    }
}

enum AppTheme: String, CaseIterable, Codable {
    case auto = "auto"
    case light = "light"
    case dark = "dark"
    
    var displayName: String {
        switch self {
        case .auto: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

enum AppButtonStyle: String, CaseIterable, Codable {
    case rounded = "rounded"
    case square = "square"
    case pills = "pills"
    
    var displayName: String {
        switch self {
        case .rounded: return "Rounded"
        case .square: return "Square"
        case .pills: return "Pills"
        }
    }
}

enum LogLevel: String, CaseIterable, Codable {
    case off = "off"
    case error = "error"
    case info = "info"
    case debug = "debug"
    
    var displayName: String {
        switch self {
        case .off: return "Off"
        case .error: return "Error"
        case .info: return "Info"
        case .debug: return "Debug"
        }
    }
}

enum AutoHideDelay: String, CaseIterable, Codable {
    case fiveSeconds = "5"
    case tenSeconds = "10"
    case fifteenSeconds = "15"
    case never = "never"
    
    var displayName: String {
        switch self {
        case .fiveSeconds: return "5 seconds"
        case .tenSeconds: return "10 seconds"
        case .fifteenSeconds: return "15 seconds"
        case .never: return "Never"
        }
    }
    
    var timeInterval: TimeInterval? {
        switch self {
        case .fiveSeconds: return 5.0
        case .tenSeconds: return 10.0
        case .fifteenSeconds: return 15.0
        case .never: return nil
        }
    }
}

enum CacheDuration: String, CaseIterable, Codable {
    case oneHour = "3600"
    case sixHours = "21600"
    case twentyFourHours = "86400"
    case sevenDays = "604800"
    
    var displayName: String {
        switch self {
        case .oneHour: return "1 hour"
        case .sixHours: return "6 hours"
        case .twentyFourHours: return "24 hours"
        case .sevenDays: return "7 days"
        }
    }
    
    var timeInterval: TimeInterval {
        return TimeInterval(rawValue) ?? 3600
    }
}

// MARK: - Main Settings Model

class QuillQuipSettings: ObservableObject {
    
    // MARK: - Published Properties
    
    // General Settings
    @Published var isEnabled: Bool = true {
        didSet { save() }
    }
    
    @Published var startAtLogin: Bool = false {
        didSet { save() }
    }
    
    @Published var showTooltipAutomatically: Bool = true {
        didSet { save() }
    }
    
    @Published var tooltipDelay: Double = 0.5 {
        didSet { save() }
    }
    
    @Published var autoHideDelay: AutoHideDelay = .tenSeconds {
        didSet { save() }
    }
    
    // AI Settings
    @Published var apiEndpoint: String = "http://127.0.0.1:8000" {
        didSet { save() }
    }
    
    @Published var requestTimeout: Double = 30.0 {
        didSet { save() }
    }
    
    @Published var maxTextLength: Int = 5000 {
        didSet { save() }
    }
    
    @Published var enableCaching: Bool = true {
        didSet { save() }
    }
    
    @Published var cacheDuration: CacheDuration = .oneHour {
        didSet { save() }
    }
    
    // Appearance Settings
    @Published var tooltipPosition: TooltipPosition = .smartPositioning {
        didSet { save() }
    }
    
    @Published var theme: AppTheme = .auto {
        didSet { save() }
    }
    
    @Published var blurIntensity: Double = 0.8 {
        didSet { save() }
    }
    
    @Published var buttonStyle: AppButtonStyle = .rounded {
        didSet { save() }
    }
    
    @Published var showKeyboardShortcuts: Bool = true {
        didSet { save() }
    }
    
    // Keyboard Shortcuts
    @Published var showTooltipShortcut: String = "" {
        didSet { save() }
    }
    
    @Published var refineShortcut: String = "r" {
        didSet { save() }
    }
    
    @Published var rephraseShortcut: String = "p" {
        didSet { save() }
    }
    
    @Published var shortenShortcut: String = "s" {
        didSet { save() }
    }
    
    @Published var extendShortcut: String = "e" {
        didSet { save() }
    }
    
    // Advanced Settings
    @Published var loggingLevel: LogLevel = .info {
        didSet { save() }
    }
    
    @Published var enablePerformanceMonitoring: Bool = false {
        didSet { save() }
    }
    
    @Published var enableDebugMode: Bool = false {
        didSet { save() }
    }
    
    @Published var showAdvancedFeatures: Bool = false {
        didSet { save() }
    }
    
    // MARK: - Computed Properties
    
    var shortcuts: [APIClient.TextOperation: String] {
        return [
            .refine: refineShortcut,
            .rephrase: rephraseShortcut,
            .shorten: shortenShortcut,
            .extend: extendShortcut
        ]
    }
    
    // MARK: - Constants
    
    private let userDefaults = UserDefaults.standard
    private let settingsKey = "QuillQuipSettings"
    
    // MARK: - Initialization
    
    static let shared = QuillQuipSettings()
    
    private init() {
        load()
        
        // Post notification when settings change
        setupChangeNotification()
    }
    
    // MARK: - Persistence
    
    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        
        do {
            let data = try encoder.encode(self.toCodableSettings())
            userDefaults.set(data, forKey: settingsKey)
            
            // Post notification
            NotificationCenter.default.post(name: .settingsChanged, object: self)
            
        } catch {
            print("❌ Failed to save settings: \(error)")
        }
    }
    
    private func load() {
        guard let data = userDefaults.data(forKey: settingsKey) else {
            print("📄 No saved settings found, using defaults")
            return
        }
        
        let decoder = JSONDecoder()
        
        do {
            let codableSettings = try decoder.decode(CodableSettings.self, from: data)
            self.fromCodableSettings(codableSettings)
            print("✅ Settings loaded successfully")
            
        } catch {
            print("❌ Failed to load settings: \(error)")
            print("📄 Using default settings")
        }
    }
    
    // MARK: - Settings Migration
    
    func migrateSettingsIfNeeded() {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let savedVersion = userDefaults.string(forKey: "QuillQuipSettingsVersion") ?? "1.0.0"
        
        if savedVersion != currentVersion {
            print("🔄 Migrating settings from \(savedVersion) to \(currentVersion)")
            
            // Perform any necessary migrations here
            performSettingsMigration(from: savedVersion, to: currentVersion)
            
            userDefaults.set(currentVersion, forKey: "QuillQuipSettingsVersion")
        }
    }
    
    private func performSettingsMigration(from oldVersion: String, to newVersion: String) {
        // Add specific migration logic here if needed
        print("✅ Settings migration completed")
    }
    
    // MARK: - Validation
    
    func validateAndCorrectSettings() {
        // Validate API endpoint
        if !isValidURL(apiEndpoint) {
            apiEndpoint = "http://127.0.0.1:8000"
        }
        
        // Validate timeout values
        if requestTimeout < 5.0 || requestTimeout > 120.0 {
            requestTimeout = 30.0
        }
        
        if tooltipDelay < 0.1 || tooltipDelay > 5.0 {
            tooltipDelay = 0.5
        }
        
        // Validate text length
        if maxTextLength < 100 || maxTextLength > 50000 {
            maxTextLength = 5000
        }
        
        // Validate blur intensity
        if blurIntensity < 0.0 || blurIntensity > 1.0 {
            blurIntensity = 0.8
        }
        
        // Validate shortcuts (ensure they're single characters)
        validateShortcut(&refineShortcut, fallback: "r")
        validateShortcut(&rephraseShortcut, fallback: "p")
        validateShortcut(&shortenShortcut, fallback: "s")
        validateShortcut(&extendShortcut, fallback: "e")
    }
    
    private func validateShortcut(_ shortcut: inout String, fallback: String) {
        if shortcut.count != 1 || !shortcut.isAlphanumeric {
            shortcut = fallback
        }
    }
    
    private func isValidURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString) else { return false }
        return url.scheme == "http" || url.scheme == "https"
    }
    
    // MARK: - Reset and Export
    
    func resetToDefaults() {
        // Reset all settings to their default values
        isEnabled = true
        startAtLogin = false
        showTooltipAutomatically = true
        tooltipDelay = 0.5
        autoHideDelay = .tenSeconds
        
        apiEndpoint = "http://127.0.0.1:8000"
        requestTimeout = 30.0
        maxTextLength = 5000
        enableCaching = true
        cacheDuration = .oneHour
        
        tooltipPosition = .smartPositioning
        theme = .auto
        blurIntensity = 0.8
        buttonStyle = .rounded
        showKeyboardShortcuts = true
        
        showTooltipShortcut = ""
        refineShortcut = "r"
        rephraseShortcut = "p"
        shortenShortcut = "s"
        extendShortcut = "e"
        
        loggingLevel = .info
        enablePerformanceMonitoring = false
        enableDebugMode = false
        showAdvancedFeatures = false
        
        print("✅ Settings reset to defaults")
    }
    
    func exportSettings() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        
        do {
            return try encoder.encode(self.toCodableSettings())
        } catch {
            print("❌ Failed to export settings: \(error)")
            return nil
        }
    }
    
    func importSettings(from data: Data) -> Bool {
        let decoder = JSONDecoder()
        
        do {
            let codableSettings = try decoder.decode(CodableSettings.self, from: data)
            self.fromCodableSettings(codableSettings)
            
            // Validate imported settings
            validateAndCorrectSettings()
            
            print("✅ Settings imported successfully")
            return true
            
        } catch {
            print("❌ Failed to import settings: \(error)")
            return false
        }
    }
    
    // MARK: - Change Notification
    
    private func setupChangeNotification() {
        // Use Combine to monitor changes and debounce saves
        let _ = objectWillChange
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] in
                // Additional processing when settings change
                self?.handleSettingsChange()
            }
    }
    
    private func handleSettingsChange() {
        // Apply theme changes immediately
        applyTheme()
        
        // Update login item status
        updateLoginItemStatus()
    }
    
    private func applyTheme() {
        // Apply theme changes to the app
        switch theme {
        case .auto:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
    
    private func updateLoginItemStatus() {
        // Update login item based on startAtLogin setting
        // This would typically use SMLoginItemSetEnabled or LaunchAtLogin framework
        print("🔄 Login item status: \(startAtLogin)")
    }
    
    // MARK: - Debug Information
    
    func getDebugInfo() -> [String: Any] {
        return [
            "settingsVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "unknown",
            "isEnabled": isEnabled,
            "apiEndpoint": apiEndpoint,
            "requestTimeout": requestTimeout,
            "tooltipPosition": tooltipPosition.rawValue,
            "theme": theme.rawValue,
            "loggingLevel": loggingLevel.rawValue,
            "shortcuts": shortcuts.mapValues { $0 },
            "lastSaved": userDefaults.object(forKey: settingsKey) != nil
        ]
    }
}

// MARK: - Codable Support

extension QuillQuipSettings {
    
    struct CodableSettings: Codable {
        // General
        let isEnabled: Bool
        let startAtLogin: Bool
        let showTooltipAutomatically: Bool
        let tooltipDelay: Double
        let autoHideDelay: AutoHideDelay
        
        // AI Settings
        let apiEndpoint: String
        let requestTimeout: Double
        let maxTextLength: Int
        let enableCaching: Bool
        let cacheDuration: CacheDuration
        
        // Appearance
        let tooltipPosition: TooltipPosition
        let theme: AppTheme
        let blurIntensity: Double
        let buttonStyle: AppButtonStyle
        let showKeyboardShortcuts: Bool
        
        // Shortcuts
        let showTooltipShortcut: String
        let refineShortcut: String
        let rephraseShortcut: String
        let shortenShortcut: String
        let extendShortcut: String
        
        // Advanced
        let loggingLevel: LogLevel
        let enablePerformanceMonitoring: Bool
        let enableDebugMode: Bool
        let showAdvancedFeatures: Bool
    }
    
    private func toCodableSettings() -> CodableSettings {
        return CodableSettings(
            isEnabled: isEnabled,
            startAtLogin: startAtLogin,
            showTooltipAutomatically: showTooltipAutomatically,
            tooltipDelay: tooltipDelay,
            autoHideDelay: autoHideDelay,
            apiEndpoint: apiEndpoint,
            requestTimeout: requestTimeout,
            maxTextLength: maxTextLength,
            enableCaching: enableCaching,
            cacheDuration: cacheDuration,
            tooltipPosition: tooltipPosition,
            theme: theme,
            blurIntensity: blurIntensity,
            buttonStyle: buttonStyle,
            showKeyboardShortcuts: showKeyboardShortcuts,
            showTooltipShortcut: showTooltipShortcut,
            refineShortcut: refineShortcut,
            rephraseShortcut: rephraseShortcut,
            shortenShortcut: shortenShortcut,
            extendShortcut: extendShortcut,
            loggingLevel: loggingLevel,
            enablePerformanceMonitoring: enablePerformanceMonitoring,
            enableDebugMode: enableDebugMode,
            showAdvancedFeatures: showAdvancedFeatures
        )
    }
    
    private func fromCodableSettings(_ codable: CodableSettings) {
        isEnabled = codable.isEnabled
        startAtLogin = codable.startAtLogin
        showTooltipAutomatically = codable.showTooltipAutomatically
        tooltipDelay = codable.tooltipDelay
        autoHideDelay = codable.autoHideDelay
        
        apiEndpoint = codable.apiEndpoint
        requestTimeout = codable.requestTimeout
        maxTextLength = codable.maxTextLength
        enableCaching = codable.enableCaching
        cacheDuration = codable.cacheDuration
        
        tooltipPosition = codable.tooltipPosition
        theme = codable.theme
        blurIntensity = codable.blurIntensity
        buttonStyle = codable.buttonStyle
        showKeyboardShortcuts = codable.showKeyboardShortcuts
        
        showTooltipShortcut = codable.showTooltipShortcut
        refineShortcut = codable.refineShortcut
        rephraseShortcut = codable.rephraseShortcut
        shortenShortcut = codable.shortenShortcut
        extendShortcut = codable.extendShortcut
        
        loggingLevel = codable.loggingLevel
        enablePerformanceMonitoring = codable.enablePerformanceMonitoring
        enableDebugMode = codable.enableDebugMode
        showAdvancedFeatures = codable.showAdvancedFeatures
    }
}

// MARK: - Extensions

extension String {
    var isAlphanumeric: Bool {
        return self.allSatisfy { $0.isLetter || $0.isNumber }
    }
}

extension Notification.Name {
    static let settingsChanged = Notification.Name("QuillQuipSettingsChanged")
}
