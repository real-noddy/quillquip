//
//  TooltipViewController.swift
//  QuillQuip
//
//  Phase 4: Advanced tooltip UI with enhanced animations, positioning, and accessibility

import AppKit
import SwiftUI
import Combine

class TooltipViewController: NSViewController {
    
    // MARK: - Properties
    
    let selectedText: String
    private let selectionCoordinates: CGPoint
    private var apiClient: APIClient
    
    // Text Replacement
    private let textReplacementEngine = TextReplacementEngine()
    private let applicationDetector = ApplicationDetector()
    private var currentApplicationCapability: ApplicationCapability?
    
    // UI Components
    private var backgroundView: NSVisualEffectView!
    private var containerView: NSView!
    private var headerStackView: NSStackView!
    private var buttonStackView: NSStackView!
    private var previewContainer: NSView!
    private var actionStackView: NSStackView!
    
    // State Management
    private var currentState: TooltipState = .initial
    private var currentOperation: APIClient.TextOperation?
    private var processedText: String = ""
    private var isProcessing = false
    private var replacementResult: ReplacementResult?
    
    // Animations and Timers
    private var autoHideTimer: Timer?
    private var loadingIndicator: NSProgressIndicator?
    private var cancellables = Set<AnyCancellable>()
    
    // Configuration
    private let maxWidth: CGFloat = 400
    private let maxHeight: CGFloat = 300
    private let cornerRadius: CGFloat = 12
    private let padding: CGFloat = 16
    private let autoHideDelay: TimeInterval = 10.0
    
    enum TooltipState {
        case initial        // Show operation buttons
        case loading       // Show loading for selected operation
        case preview       // Show suggestion with apply/cancel
        case error         // Show error message
        case applied       // Brief success state
    }
    
    // MARK: - Initialization
    
    init(selectedText: String, coordinates: CGPoint, apiClient: APIClient) {
        self.selectedText = selectedText
        self.selectionCoordinates = coordinates
        self.apiClient = apiClient
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    deinit {
        autoHideTimer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - View Lifecycle
    
    override func loadView() {
        view = NSView()
        setupUI()
        setupAccessibility()
        setupAutoHide()
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Detect current application capabilities
        currentApplicationCapability = applicationDetector.detectCurrentApplicationCapabilities()
        
        // Monitor API client state
        setupAPIClientObservers()
        
        // Setup text replacement observers
        setupTextReplacementObservers()
        
        // Animate in
        animateIn()
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        // Create background with blur effect
        backgroundView = NSVisualEffectView()
        backgroundView.material = .popover
        backgroundView.blendingMode = .behindWindow
        backgroundView.state = .active
        backgroundView.wantsLayer = true
        backgroundView.layer?.cornerRadius = cornerRadius
        backgroundView.layer?.masksToBounds = true
        
        // Add subtle shadow
        backgroundView.shadow = NSShadow()
        backgroundView.shadow?.shadowColor = NSColor.black.withAlphaComponent(0.2)
        backgroundView.shadow?.shadowOffset = NSSize(width: 0, height: -5)
        backgroundView.shadow?.shadowBlurRadius = 10
        
        view.addSubview(backgroundView)
        
        // Create container for content
        containerView = NSView()
        backgroundView.addSubview(containerView)
        
        // Setup layout
        setupInitialLayout()
        updateUIForState(.initial)
    }
    
    private func setupInitialLayout() {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            // Background view constraints
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            // Container constraints
            containerView.topAnchor.constraint(equalTo: backgroundView.topAnchor, constant: padding),
            containerView.leadingAnchor.constraint(equalTo: backgroundView.leadingAnchor, constant: padding),
            containerView.trailingAnchor.constraint(equalTo: backgroundView.trailingAnchor, constant: -padding),
            containerView.bottomAnchor.constraint(equalTo: backgroundView.bottomAnchor, constant: -padding),
            
            // Size constraints
            view.widthAnchor.constraint(lessThanOrEqualToConstant: maxWidth),
            view.heightAnchor.constraint(lessThanOrEqualToConstant: maxHeight)
        ])
    }
    
    private func createHeaderView() -> NSStackView {
        let stackView = NSStackView()
        stackView.orientation = .horizontal
        stackView.spacing = 8
        stackView.distribution = .fill
        stackView.alignment = .centerY
        
        // QuillQuip icon and title
        let iconView = NSImageView()
        iconView.image = NSImage(systemSymbolName: "pencil.circle.fill", accessibilityDescription: nil)
        iconView.contentTintColor = .controlAccentColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.widthAnchor.constraint(equalToConstant: 16).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 16).isActive = true
        
        let titleLabel = NSTextField(labelWithString: "QuillQuip")
        titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .labelColor
        
        // Close button
        let closeButton = NSButton()
        closeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close")
        closeButton.isBordered = false
        closeButton.bezelStyle = .regularSquare
        closeButton.contentTintColor = .secondaryLabelColor
        closeButton.target = self
        closeButton.action = #selector(closeTooltip)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.widthAnchor.constraint(equalToConstant: 16).isActive = true
        closeButton.heightAnchor.constraint(equalToConstant: 16).isActive = true
        
        // Setup accessibility
        closeButton.setAccessibilityLabel("Close QuillQuip")
        closeButton.setAccessibilityRole(.button)
        
        stackView.addArrangedSubview(iconView)
        stackView.addArrangedSubview(titleLabel)
        stackView.addArrangedSubview(NSView()) // Spacer
        stackView.addArrangedSubview(closeButton)
        
        return stackView
    }
    
    private func createSelectedTextPreview() -> NSView {
        let containerView = NSView()
        
        let titleLabel = NSTextField(labelWithString: "Selected Text:")
        titleLabel.font = NSFont.systemFont(ofSize: 11)
        titleLabel.textColor = .secondaryLabelColor
        
        let textView = NSTextField(wrappingLabelWithString: selectedText)
        textView.font = NSFont.systemFont(ofSize: 12)
        textView.textColor = .labelColor
        textView.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.5)
        textView.wantsLayer = true
        textView.layer?.cornerRadius = 6
        textView.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.1).cgColor
        textView.lineBreakMode = .byWordWrapping
        textView.maximumNumberOfLines = 3
        
        // Add padding to text view
        textView.translatesAutoresizingMaskIntoConstraints = false
        let paddedTextContainer = NSView()
        paddedTextContainer.addSubview(textView)
        paddedTextContainer.wantsLayer = true
        paddedTextContainer.layer?.cornerRadius = 6
        paddedTextContainer.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.1).cgColor
        
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: paddedTextContainer.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: paddedTextContainer.leadingAnchor, constant: 8),
            textView.trailingAnchor.constraint(equalTo: paddedTextContainer.trailingAnchor, constant: -8),
            textView.bottomAnchor.constraint(equalTo: paddedTextContainer.bottomAnchor, constant: -8)
        ])
        
        // Container layout
        containerView.addSubview(titleLabel)
        containerView.addSubview(paddedTextContainer)
        
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        paddedTextContainer.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            
            paddedTextContainer.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            paddedTextContainer.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            paddedTextContainer.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            paddedTextContainer.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        
        return containerView
    }
    
    private func createOperationButtons() -> NSStackView {
        let stackView = NSStackView()
        stackView.orientation = .vertical
        stackView.spacing = 8
        stackView.distribution = .fillEqually
        stackView.alignment = .centerX
        
        // Title
        let titleLabel = NSTextField(labelWithString: "Choose an action:")
        titleLabel.font = NSFont.systemFont(ofSize: 11)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.alignment = .center
        
        // First row: Refine, Rephrase, Shorten
        let firstRowStack = NSStackView()
        firstRowStack.orientation = .horizontal
        firstRowStack.spacing = 8
        firstRowStack.distribution = .fillEqually
        
        let operations = [APIClient.TextOperation.refine, .rephrase, .shorten]
        for operation in operations {
            let button = createOperationButton(for: operation)
            firstRowStack.addArrangedSubview(button)
        }
        
        // Second row: Extend (centered)
        let secondRowStack = NSStackView()
        secondRowStack.orientation = .horizontal
        secondRowStack.spacing = 8
        secondRowStack.distribution = .fillEqually
        
        let extendButton = createOperationButton(for: .extend)
        secondRowStack.addArrangedSubview(NSView()) // Spacer
        secondRowStack.addArrangedSubview(extendButton)
        secondRowStack.addArrangedSubview(NSView()) // Spacer
        
        stackView.addArrangedSubview(titleLabel)
        stackView.addArrangedSubview(firstRowStack)
        stackView.addArrangedSubview(secondRowStack)
        
        return stackView
    }
    
    private func createOperationButton(for operation: APIClient.TextOperation) -> NSButton {
        let button = NSButton()
        button.title = operation.displayName
        button.image = NSImage(systemSymbolName: operation.systemImage, accessibilityDescription: nil)
        button.imagePosition = .imageAbove
        button.isBordered = true
        button.bezelStyle = .rounded
        button.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        button.target = self
        button.action = #selector(operationButtonClicked(_:))
        button.tag = operation.hashValue
        
        // Style the button
        button.contentTintColor = .controlAccentColor
        button.wantsLayer = true
        button.layer?.cornerRadius = 8
        button.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.1).cgColor
        
        // Size constraints
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 90).isActive = true
        button.heightAnchor.constraint(equalToConstant: 60).isActive = true
        
        // Accessibility
        button.setAccessibilityLabel("\(operation.displayName): \(operation.description)")
        button.setAccessibilityRole(.button)
        button.toolTip = "\(operation.description)\nBest for: \(operation.bestFor)\nEstimated time: \(operation.estimatedTime)"
        
        return button
    }
    
    private func createLoadingView(for operation: APIClient.TextOperation) -> NSView {
        let containerView = NSView()
        
        let stackView = NSStackView()
        stackView.orientation = .vertical
        stackView.spacing = 12
        stackView.alignment = .centerX
        
        // Loading indicator
        let progressIndicator = NSProgressIndicator()
        progressIndicator.style = .spinning
        progressIndicator.controlSize = .regular
        progressIndicator.startAnimation(nil)
        self.loadingIndicator = progressIndicator
        
        // Loading text
        let loadingLabel = NSTextField(labelWithString: "Processing with \(operation.displayName)...")
        loadingLabel.font = NSFont.systemFont(ofSize: 12)
        loadingLabel.textColor = .labelColor
        loadingLabel.alignment = .center
        
        let subLabel = NSTextField(labelWithString: operation.description)
        subLabel.font = NSFont.systemFont(ofSize: 10)
        subLabel.textColor = .secondaryLabelColor
        subLabel.alignment = .center
        
        stackView.addArrangedSubview(progressIndicator)
        stackView.addArrangedSubview(loadingLabel)
        stackView.addArrangedSubview(subLabel)
        
        containerView.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            stackView.leadingAnchor.constraint(greaterThanOrEqualTo: containerView.leadingAnchor),
            stackView.trailingAnchor.constraint(lessThanOrEqualTo: containerView.trailingAnchor),
            containerView.heightAnchor.constraint(equalToConstant: 100)
        ])
        
        // Accessibility
        containerView.setAccessibilityLabel("Processing text with \(operation.displayName)")
        containerView.setAccessibilityRole(.group)
        
        return containerView
    }
    
    private func createPreviewView() -> NSView {
        let containerView = NSView()
        
        let stackView = NSStackView()
        stackView.orientation = .vertical
        stackView.spacing = 8
        stackView.alignment = .leading
        
        // Header with operation name
        let headerStackView = NSStackView()
        headerStackView.orientation = .horizontal
        headerStackView.spacing = 8
        headerStackView.distribution = .fill
        
        let resultLabel = NSTextField(labelWithString: "Result:")
        resultLabel.font = NSFont.systemFont(ofSize: 11)
        resultLabel.textColor = .secondaryLabelColor
        
        if let operation = currentOperation {
            let operationLabel = NSTextField(labelWithString: "(\(operation.displayName))")
            operationLabel.font = NSFont.systemFont(ofSize: 11)
            operationLabel.textColor = .controlAccentColor
            headerStackView.addArrangedSubview(operationLabel)
        }
        
        // Copy button
        let copyButton = NSButton(title: "Copy", target: self, action: #selector(copyResult))
        copyButton.controlSize = .mini
        copyButton.font = NSFont.systemFont(ofSize: 10)
        
        headerStackView.addArrangedSubview(resultLabel)
        headerStackView.addArrangedSubview(NSView()) // Spacer
        headerStackView.addArrangedSubview(copyButton)
        
        // Preview text
        let previewTextView = NSTextField(wrappingLabelWithString: processedText)
        previewTextView.font = NSFont.systemFont(ofSize: 12)
        previewTextView.textColor = .labelColor
        previewTextView.isSelectable = true
        previewTextView.wantsLayer = true
        previewTextView.layer?.cornerRadius = 6
        previewTextView.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.1).cgColor
        previewTextView.lineBreakMode = .byWordWrapping
        previewTextView.maximumNumberOfLines = 5
        
        // Add padding to preview
        let paddedPreviewContainer = NSView()
        paddedPreviewContainer.addSubview(previewTextView)
        paddedPreviewContainer.wantsLayer = true
        paddedPreviewContainer.layer?.cornerRadius = 6
        paddedPreviewContainer.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.1).cgColor
        
        previewTextView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            previewTextView.topAnchor.constraint(equalTo: paddedPreviewContainer.topAnchor, constant: 8),
            previewTextView.leadingAnchor.constraint(equalTo: paddedPreviewContainer.leadingAnchor, constant: 8),
            previewTextView.trailingAnchor.constraint(equalTo: paddedPreviewContainer.trailingAnchor, constant: -8),
            previewTextView.bottomAnchor.constraint(equalTo: paddedPreviewContainer.bottomAnchor, constant: -8)
        ])
        
        stackView.addArrangedSubview(headerStackView)
        stackView.addArrangedSubview(paddedPreviewContainer)
        
        containerView.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: containerView.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            headerStackView.leadingAnchor.constraint(equalTo: stackView.leadingAnchor),
            headerStackView.trailingAnchor.constraint(equalTo: stackView.trailingAnchor)
        ])
        
        // Accessibility
        previewTextView.setAccessibilityLabel("Processed text result")
        previewTextView.setAccessibilityRole(.textArea)
        
        return containerView
    }
    
    private func createActionButtons() -> NSStackView {
        let stackView = NSStackView()
        stackView.orientation = .horizontal
        stackView.spacing = 8
        
        let tryAnotherButton = NSButton(title: "Try Another", target: self, action: #selector(tryAnotherOperation))
        tryAnotherButton.controlSize = .regular
        tryAnotherButton.bezelStyle = .rounded
        
        let applyButton = NSButton(title: "Apply Changes", target: self, action: #selector(applyChanges))
        applyButton.controlSize = .regular
        applyButton.bezelStyle = .rounded
        applyButton.keyEquivalent = "\r" // Return key
        applyButton.contentTintColor = .controlAccentColor
        applyButton.hasDestructiveAction = false
        
        // Add undo button if there's undo history
        if !textReplacementEngine.undoHistory.isEmpty {
            let undoButton = NSButton(title: "Undo Last", target: self, action: #selector(undoLastChange))
            undoButton.controlSize = .regular
            undoButton.bezelStyle = .rounded
            undoButton.contentTintColor = .systemOrange
            
            // Style undo button
            undoButton.wantsLayer = true
            undoButton.layer?.cornerRadius = 6
            
            // Accessibility
            undoButton.setAccessibilityLabel("Undo the last text replacement")
            
            stackView.addArrangedSubview(undoButton)
            stackView.distribution = .fillEqually
        } else {
            stackView.distribution = .fillEqually
        }
        
        // Style buttons
        tryAnotherButton.wantsLayer = true
        tryAnotherButton.layer?.cornerRadius = 6
        
        applyButton.wantsLayer = true
        applyButton.layer?.cornerRadius = 6
        applyButton.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        
        // Accessibility
        tryAnotherButton.setAccessibilityLabel("Try another operation")
        applyButton.setAccessibilityLabel("Apply the processed text changes")
        
        stackView.addArrangedSubview(tryAnotherButton)
        stackView.addArrangedSubview(applyButton)
        
        return stackView
    }
    
    private func refreshActionButtons() {
        guard let actionStackView = actionStackView else { return }
        
        // Remove old action buttons
        actionStackView.arrangedSubviews.forEach { subview in
            actionStackView.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
        
        // Create new action buttons
        let newActionButtons = createActionButtons()
        for subview in newActionButtons.arrangedSubviews {
            actionStackView.addArrangedSubview(subview)
        }
    }
    
    private func createErrorView() -> NSView {
        let containerView = NSView()
        
        let stackView = NSStackView()
        stackView.orientation = .vertical
        stackView.spacing = 8
        stackView.alignment = .centerX
        
        let errorIcon = NSImageView()
        errorIcon.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Error")
        errorIcon.contentTintColor = .systemOrange
        errorIcon.translatesAutoresizingMaskIntoConstraints = false
        errorIcon.widthAnchor.constraint(equalToConstant: 24).isActive = true
        errorIcon.heightAnchor.constraint(equalToConstant: 24).isActive = true
        
        let errorLabel = NSTextField(labelWithString: "Processing failed")
        errorLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        errorLabel.textColor = .labelColor
        errorLabel.alignment = .center
        
        let errorMessage = NSTextField(wrappingLabelWithString: processedText.isEmpty ? "Please try again" : processedText)
        errorMessage.font = NSFont.systemFont(ofSize: 10)
        errorMessage.textColor = .secondaryLabelColor
        errorMessage.alignment = .center
        errorMessage.maximumNumberOfLines = 2
        
        let retryButton = NSButton(title: "Try Again", target: self, action: #selector(tryAnotherOperation))
        retryButton.controlSize = .small
        retryButton.bezelStyle = .rounded
        
        stackView.addArrangedSubview(errorIcon)
        stackView.addArrangedSubview(errorLabel)
        stackView.addArrangedSubview(errorMessage)
        stackView.addArrangedSubview(retryButton)
        
        containerView.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            stackView.leadingAnchor.constraint(greaterThanOrEqualTo: containerView.leadingAnchor),
            stackView.trailingAnchor.constraint(lessThanOrEqualTo: containerView.trailingAnchor),
            containerView.heightAnchor.constraint(equalToConstant: 120)
        ])
        
        return containerView
    }
    
    // MARK: - State Management
    
    private func updateUIForState(_ state: TooltipState) {
        currentState = state
        
        // Clear container
        containerView.subviews.forEach { $0.removeFromSuperview() }
        
        // Create header (always present)
        headerStackView = createHeaderView()
        containerView.addSubview(headerStackView)
        headerStackView.translatesAutoresizingMaskIntoConstraints = false
        
        var contentView: NSView
        var showActionButtons = false
        
        switch state {
        case .initial:
            let textPreview = createSelectedTextPreview()
            let operationButtons = createOperationButtons()
            
            let stackView = NSStackView()
            stackView.orientation = .vertical
            stackView.spacing = 12
            stackView.addArrangedSubview(textPreview)
            stackView.addArrangedSubview(operationButtons)
            
            contentView = stackView
            
        case .loading:
            guard let operation = currentOperation else { return }
            contentView = createLoadingView(for: operation)
            
        case .preview:
            let previewView = createPreviewView()
            contentView = previewView
            showActionButtons = true
            
        case .error:
            contentView = createErrorView()
            
        case .applied:
            // Show detailed success message with strategy info
            let successView = NSView()
            let stackView = NSStackView()
            stackView.orientation = .vertical
            stackView.spacing = 4
            stackView.alignment = .centerX
            
            let successIcon = NSImageView()
            successIcon.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Success")
            successIcon.contentTintColor = .systemGreen
            successIcon.translatesAutoresizingMaskIntoConstraints = false
            successIcon.widthAnchor.constraint(equalToConstant: 20).isActive = true
            successIcon.heightAnchor.constraint(equalToConstant: 20).isActive = true
            
            let successLabel = NSTextField(labelWithString: "✅ Text replaced successfully!")
            successLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
            successLabel.textColor = .systemGreen
            successLabel.alignment = .center
            
            // Show strategy used if available
            if let result = replacementResult {
                let strategyLabel = NSTextField(labelWithString: "Using: \(result.strategy)")
                strategyLabel.font = NSFont.systemFont(ofSize: 10)
                strategyLabel.textColor = .secondaryLabelColor
                strategyLabel.alignment = .center
                
                stackView.addArrangedSubview(successIcon)
                stackView.addArrangedSubview(successLabel)
                stackView.addArrangedSubview(strategyLabel)
            } else {
                stackView.addArrangedSubview(successIcon)
                stackView.addArrangedSubview(successLabel)
            }
            
            // Show application info if available
            if let appCapability = currentApplicationCapability {
                let appLabel = NSTextField(labelWithString: "in \(appCapability.name)")
                appLabel.font = NSFont.systemFont(ofSize: 10)
                appLabel.textColor = .tertiaryLabelColor
                appLabel.alignment = .center
                
                stackView.addArrangedSubview(appLabel)
            }
            
            successView.addSubview(stackView)
            stackView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                stackView.centerXAnchor.constraint(equalTo: successView.centerXAnchor),
                stackView.centerYAnchor.constraint(equalTo: successView.centerYAnchor),
                stackView.leadingAnchor.constraint(greaterThanOrEqualTo: successView.leadingAnchor),
                stackView.trailingAnchor.constraint(lessThanOrEqualTo: successView.trailingAnchor),
                successView.heightAnchor.constraint(equalToConstant: 80)
            ])
            
            contentView = successView
            
            // Auto-hide after success
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.closeTooltip()
            }
        }
        
        containerView.addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        
        // Action buttons (if needed)
        if showActionButtons {
            actionStackView = createActionButtons()
            containerView.addSubview(actionStackView)
            actionStackView.translatesAutoresizingMaskIntoConstraints = false
            
            NSLayoutConstraint.activate([
                headerStackView.topAnchor.constraint(equalTo: containerView.topAnchor),
                headerStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                headerStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                
                contentView.topAnchor.constraint(equalTo: headerStackView.bottomAnchor, constant: 12),
                contentView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                contentView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                
                actionStackView.topAnchor.constraint(equalTo: contentView.bottomAnchor, constant: 12),
                actionStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                actionStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                actionStackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
            ])
        } else {
            NSLayoutConstraint.activate([
                headerStackView.topAnchor.constraint(equalTo: containerView.topAnchor),
                headerStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                headerStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                
                contentView.topAnchor.constraint(equalTo: headerStackView.bottomAnchor, constant: 12),
                contentView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                contentView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                contentView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
            ])
        }
        
        // Update window size
        updateWindowSize()
        
        // Reset auto-hide timer
        resetAutoHideTimer()
    }
    
    private func updateWindowSize() {
        guard let window = view.window else { return }
        
        // Calculate required size
        let requiredSize = view.fittingSize
        let newSize = NSSize(
            width: min(requiredSize.width, maxWidth),
            height: min(requiredSize.height, maxHeight)
        )
        
        // Animate size change
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            
            var frame = window.frame
            let sizeDelta = NSSize(
                width: newSize.width - frame.width,
                height: newSize.height - frame.height
            )
            
            frame.size = newSize
            frame.origin.y -= sizeDelta.height // Keep top position fixed
            
            window.animator().setFrame(frame, display: true)
        }
    }
    
    // MARK: - Actions
    
    @objc private func operationButtonClicked(_ sender: NSButton) {
        guard !isProcessing else { return }
        
        let operations = APIClient.TextOperation.allCases
        guard let operation = operations.first(where: { $0.hashValue == sender.tag }) else { return }
        
        processText(with: operation)
    }
    
    @objc private func copyResult() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(processedText, forType: .string)
        
        // Show brief feedback
        showBriefFeedback("Copied to clipboard")
    }
    
    @objc private func tryAnotherOperation() {
        updateUIForState(.initial)
        currentOperation = nil
        processedText = ""
        isProcessing = false
        loadingIndicator?.stopAnimation(nil)
        loadingIndicator = nil
    }
    
    @objc private func applyChanges() {
        replaceSelectedText(with: processedText)
        // updateUIForState(.applied) is called from replaceSelectedText based on result
    }
    
    @objc private func undoLastChange() {
        Task {
            let success = await textReplacementEngine.undoLastReplacement()
            
            await MainActor.run {
                if success {
                    self.showBriefFeedback("✅ Undo successful")
                    // Hide tooltip after undo
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self.closeTooltip()
                    }
                } else {
                    self.showBriefFeedback("❌ Undo failed")
                }
            }
        }
    }
    
    @objc private func closeTooltip() {
        animateOut {
            NotificationCenter.default.post(name: .dismissTooltip, object: nil)
        }
    }
    
    // MARK: - Text Processing
    
    private func processText(with operation: APIClient.TextOperation) {
        guard !isProcessing else { return }
        
        isProcessing = true
        currentOperation = operation
        updateUIForState(.loading)
        
        Task {
            do {
                let response = try await apiClient.processText(
                    selectedText,
                    operation: operation,
                    includeMetadata: true
                )
                
                await MainActor.run {
                    self.processedText = response.processedText
                    self.isProcessing = false
                    self.loadingIndicator?.stopAnimation(nil)
                    self.loadingIndicator = nil
                    
                    if response.success {
                        self.updateUIForState(.preview)
                    } else {
                        self.updateUIForState(.error)
                    }
                }
                
            } catch {
                await MainActor.run {
                    self.processedText = "Error: \(error.localizedDescription)"
                    self.isProcessing = false
                    self.loadingIndicator?.stopAnimation(nil)
                    self.loadingIndicator = nil
                    self.updateUIForState(.error)
                }
            }
        }
    }
    
    private func replaceSelectedText(with newText: String) {
        // Use the TextReplacementEngine for actual text replacement
        Task {
            let result = await textReplacementEngine.replaceSelectedText(with: newText)
            
            await MainActor.run {
                self.replacementResult = result
                
                if result.success {
                    // Show success state briefly
                    self.updateUIForState(.applied)
                    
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
                    
                } else {
                    // Show error with details
                    self.processedText = result.error ?? "Text replacement failed"
                    self.updateUIForState(.error)
                    
                    // Post failure notification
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
    
    // MARK: - Animations
    
    private func animateIn() {
        view.wantsLayer = true
        view.alphaValue = 0.0
        view.layer?.transform = CATransform3DMakeScale(0.95, 0.95, 1.0)
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            context.allowsImplicitAnimation = true
            
            view.animator().alphaValue = 1.0
            view.layer?.transform = CATransform3DIdentity
        }
    }
    
    func animateOut(completion: @escaping () -> Void) {
        view.wantsLayer = true
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            context.allowsImplicitAnimation = true
            
            view.animator().alphaValue = 0.0
            view.layer?.transform = CATransform3DMakeScale(0.95, 0.95, 1.0)
        }, completionHandler: completion)
    }
    
    private func showBriefFeedback(_ message: String) {
        // Create temporary feedback overlay
        let feedbackLabel = NSTextField(labelWithString: message)
        feedbackLabel.font = NSFont.systemFont(ofSize: 10)
        feedbackLabel.textColor = .systemGreen
        feedbackLabel.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.1)
        feedbackLabel.wantsLayer = true
        feedbackLabel.layer?.cornerRadius = 4
        feedbackLabel.alignment = .center
        
        view.addSubview(feedbackLabel)
        feedbackLabel.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            feedbackLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            feedbackLabel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),
            feedbackLabel.widthAnchor.constraint(equalToConstant: 120),
            feedbackLabel.heightAnchor.constraint(equalToConstant: 20)
        ])
        
        feedbackLabel.alphaValue = 0.0
        
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            feedbackLabel.animator().alphaValue = 1.0
        }, completionHandler: {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                NSAnimationContext.runAnimationGroup({ context in
                    context.duration = 0.2
                    feedbackLabel.animator().alphaValue = 0.0
                }, completionHandler: {
                    feedbackLabel.removeFromSuperview()
                })
            }
        })
    }
    
    // MARK: - Auto Hide
    
    private func setupAutoHide() {
        resetAutoHideTimer()
        
        // Track mouse movements
        NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            if event.type == .leftMouseDown || event.type == .rightMouseDown {
                // Check if click is outside tooltip
                if let window = self?.view.window,
                   !window.frame.contains(event.locationInWindow) {
                    self?.closeTooltip()
                }
            }
            return event
        }
    }
    
    func resetAutoHideTimer() {
        autoHideTimer?.invalidate()
        
        autoHideTimer = Timer.scheduledTimer(withTimeInterval: autoHideDelay, repeats: false) { [weak self] _ in
            self?.closeTooltip()
        }
    }
    
    // MARK: - API Client Observers
    
    private func setupAPIClientObservers() {
        // Monitor connection state
        apiClient.$isConnected
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isConnected in
                if !isConnected && self?.currentState == .loading {
                    self?.processedText = "Connection to QuillQuip backend lost"
                    self?.updateUIForState(.error)
                }
            }
            .store(in: &cancellables)
        
        // Monitor processing state
        apiClient.$isProcessing
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isProcessing in
                // Could add additional UI feedback here
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Text Replacement Observers
    
    private func setupTextReplacementObservers() {
        // Monitor text replacement state
        textReplacementEngine.$isReplacing
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isReplacing in
                // Could add loading state for replacement here
            }
            .store(in: &cancellables)
        
        // Monitor undo history
        textReplacementEngine.$undoHistory
            .receive(on: DispatchQueue.main)
            .sink { [weak self] undoHistory in
                // Update UI to show/hide undo button if needed
                if !undoHistory.isEmpty && self?.currentState == .preview {
                    // Refresh action buttons to show undo option
                    self?.refreshActionButtons()
                }
            }
            .store(in: &cancellables)
        
        // Listen for fallback notifications
        NotificationCenter.default.publisher(for: .textReplacementFallback)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                if let message = notification.userInfo?["message"] as? String {
                    self?.showBriefFeedback(message)
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Accessibility
    
    private func setupAccessibility() {
        view.setAccessibilityLabel("QuillQuip Text Processing Tooltip")
        view.setAccessibilityRole(.group)
        
        // Handle escape key
        view.addGestureRecognizer(NSGestureRecognizer())
    }
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape key
            closeTooltip()
        } else {
            super.keyDown(with: event)
        }
    }
}

// MARK: - Tooltip Window

class TooltipWindow: NSWindow {
    
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    
    init(viewController: TooltipViewController, at point: CGPoint) {
        super.init(
            contentRect: NSRect(origin: point, size: NSSize(width: 350, height: 200)),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        contentViewController = viewController
        backgroundColor = .clear
        hasShadow = false // We handle shadow in the view
        level = .floating
        isOpaque = false
        ignoresMouseEvents = false
        
        // Position with smart edge detection
        positionTooltip(at: point)
        
        // Make window appear
        makeKeyAndOrderFront(nil)
    }
    
    func positionTooltip(at point: CGPoint) {
        guard let screen = NSScreen.main else { return }
        
        let screenFrame = screen.visibleFrame
        var windowFrame = frame
        
        // Start with requested position, offset slightly to avoid covering selected text
        windowFrame.origin = CGPoint(x: point.x + 10, y: point.y - windowFrame.height - 10)
        
        // Adjust for screen edges with padding
        let padding: CGFloat = 20
        
        // Right edge
        if windowFrame.maxX > screenFrame.maxX - padding {
            windowFrame.origin.x = point.x - windowFrame.width - 10
        }
        
        // Bottom edge (remember macOS coordinates)
        if windowFrame.minY < screenFrame.minY + padding {
            windowFrame.origin.y = point.y + 30 // Show below selection instead
        }
        
        // Left edge
        if windowFrame.minX < screenFrame.minX + padding {
            windowFrame.origin.x = screenFrame.minX + padding
        }
        
        // Top edge
        if windowFrame.maxY > screenFrame.maxY - padding {
            windowFrame.origin.y = screenFrame.maxY - windowFrame.height - padding
        }
        
        setFrame(windowFrame, display: true)
    }
    
    override func awakeFromNib() {
        super.awakeFromNib()
        orderFrontRegardless()
    }
}
