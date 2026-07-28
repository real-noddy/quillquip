//
//  ContentView.swift
//  QuillQuip
//
//  Main settings and status view for QuillQuip

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var accessibilityManager: AccessibilityManager
    @EnvironmentObject var textMonitor: TextSelectionMonitor
    @EnvironmentObject var apiClient: APIClient
    @EnvironmentObject var tooltipManager: TooltipManager
    
    @State private var isBackendHealthy = false
    @State private var backendStatus = "Checking..."
    @State private var selectedText = "No text selected"
    @State private var lastProcessedResult = ""
    @State private var showingTestResult = false
    @State private var testOperation: APIClient.TextOperation = .refine
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    Image(systemName: "pencil.circle.fill")
                        .font(.largeTitle)
                        .foregroundColor(.blue)
                    VStack(alignment: .leading) {
                        Text("QuillQuip")
                            .font(.title)
                            .fontWeight(.bold)
                        Text("AI Writing Assistant")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Circle()
                        .fill(isBackendHealthy ? .green : .red)
                        .frame(width: 12, height: 12)
                }
                
                // Status Section
                GroupBox("Status") {
                    VStack(alignment: .leading, spacing: 12) {
                        StatusRow(
                            title: "Accessibility Permissions",
                            status: accessibilityManager.hasPermissions ? "Granted" : "Required",
                            isGood: accessibilityManager.hasPermissions,
                            action: accessibilityManager.hasPermissions ? nil : {
                                accessibilityManager.requestPermissions()
                            }
                        )
                        
                        StatusRow(
                            title: "Text Monitoring",
                            status: textMonitor.isMonitoring ? "Active" : "Inactive",
                            isGood: textMonitor.isMonitoring,
                            action: textMonitor.isMonitoring ? nil : {
                                textMonitor.startMonitoring()
                            }
                        )
                        
                        StatusRow(
                            title: "Backend Connection",
                            status: backendStatus,
                            isGood: isBackendHealthy,
                            action: isBackendHealthy ? nil : {
                                Task { await checkBackendHealth() }
                            }
                        )
                        
                        StatusRow(
                            title: "Tooltip System",
                            status: tooltipManager.isTooltipVisible ? "Active" : "Ready",
                            isGood: true, // Tooltip system doesn't have a "bad" state
                            action: nil
                        )
                    }
                }
                
                // Current Selection
                GroupBox("Current Selection") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(selectedText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                        
                        if selectedText != "No text selected" {
                            HStack {
                                Picker("Operation", selection: $testOperation) {
                                    ForEach(APIClient.TextOperation.allCases, id: \.self) { operation in
                                        Text(operation.displayName).tag(operation)
                                    }
                                }
                                .pickerStyle(.menu)
                                
                                Button("Process Text") {
                                    Task {
                                        await processSelectedText()
                                    }
                                }
                                .disabled(!isBackendHealthy || selectedText == "No text selected")
                            }
                        }
                    }
                }
                
                // Test Section
                GroupBox("Test QuillQuip") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Test the text processing and tooltip system:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        HStack {
                            Button("Test with Sample Text") {
                                selectedText = "This is a sample text that needs to be improved and refined for better clarity."
                            }
                            
                            Button("Test Tooltip") {
                                tooltipManager.forceShowTooltip()
                            }
                            .disabled(!isBackendHealthy)
                            
                            Spacer()
                            
                            Button("Clear") {
                                selectedText = "No text selected"
                                lastProcessedResult = ""
                            }
                        }
                        
                        if !lastProcessedResult.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Result:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(lastProcessedResult)
                                    .textSelection(.enabled)
                                    .padding(8)
                                    .background(.gray.opacity(0.1))
                                    .cornerRadius(6)
                            }
                        }
                    }
                }
                
                Spacer()
                
                // Actions
                HStack {
                    Button("Refresh Status") {
                        Task {
                            await checkBackendHealth()
                            accessibilityManager.checkPermissions()
                        }
                    }
                    
                    Spacer()
                    
                    Button("Quit QuillQuip") {
                        NSApplication.shared.terminate(nil)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear {
            setupTextMonitoring()
            Task {
                await checkBackendHealth()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .textSelected)) { notification in
            if let text = notification.userInfo?["text"] as? String {
                selectedText = text
            }
        }
    }
    
    private func setupTextMonitoring() {
        // Start monitoring if permissions are available
        if accessibilityManager.hasPermissions && !textMonitor.isMonitoring {
            textMonitor.startMonitoring()
        }
    }
    
    private func checkBackendHealth() async {
        backendStatus = "Checking..."
        isBackendHealthy = await apiClient.checkHealth()
        
        if isBackendHealthy {
            backendStatus = "Connected"
        } else {
            backendStatus = "Offline"
        }
    }
    
    private func processSelectedText() async {
        guard !selectedText.isEmpty && selectedText != "No text selected" else { return }
        
        do {
            let result = try await apiClient.processText(selectedText, operation: testOperation)
            lastProcessedResult = result.processedText
            showingTestResult = true
        } catch {
            lastProcessedResult = "Error: \(error.localizedDescription)"
            showingTestResult = true
        }
    }
}

struct StatusRow: View {
    let title: String
    let status: String
    let isGood: Bool
    let action: (() -> Void)?
    
    var body: some View {
        HStack {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack {
                Image(systemName: isGood ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(isGood ? .green : .red)
                Text(status)
                    .foregroundColor(isGood ? .green : .red)
                    .font(.caption)
            }
            
            if let action = action {
                Button("Fix") {
                    action()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }
}
