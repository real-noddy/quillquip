//
//  SelectionContext.swift
//  QuillQuip
//
//  Remembers the source app/field for the current text selection so
//  replacement can target the right place even after the tooltip appears.
//

import AppKit
import ApplicationServices

final class SelectionContext {
    static let shared = SelectionContext()
    
    private(set) var element: AXUIElement?
    private(set) var application: NSRunningApplication?
    private(set) var selectedText: String = ""
    private(set) var coordinates: CGPoint = .zero
    private(set) var updatedAt: Date = .distantPast
    
    private init() {}
    
    func update(
        element: AXUIElement?,
        application: NSRunningApplication?,
        selectedText: String,
        coordinates: CGPoint
    ) {
        self.element = element
        self.application = application
        self.selectedText = selectedText
        self.coordinates = coordinates
        self.updatedAt = Date()
    }
    
    func clear() {
        element = nil
        application = nil
        selectedText = ""
        coordinates = .zero
        updatedAt = .distantPast
    }
    
    /// Fresh enough to trust for a replace action (selection can go stale quickly).
    var isFresh: Bool {
        Date().timeIntervalSince(updatedAt) < 120
    }
}
