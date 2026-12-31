import AppKit
import LearnCore
import LearnUI
import SQLCore
import SwiftUI

@MainActor
enum CodePalette {
    static let editor = EditorPalette(
        text: text, accent: NSColor(Theme.link), lineNumber: NSColor(Theme.tertiary),
        error: NSColor(Theme.fail), warning: NSColor(Theme.warn),
        background: NSColor(Theme.panel), gutter: NSColor(Theme.panel), gutterEdge: NSColor(Theme.hairline),
        token: color
    )

    static func color(_ kind: HighlightKind) -> NSColor {
        switch kind {
        case .keyword: NSColor(TokenPalette.keyword)
        case .type: NSColor(TokenPalette.type)
        case .function: NSColor(TokenPalette.identifier)
        case .string: NSColor(TokenPalette.string)
        case .number: NSColor(TokenPalette.number)
        case .comment: NSColor(TokenPalette.comment)
        case .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        case .identifier: NSColor(Theme.text)
        case .parameter: NSColor(TokenPalette.number)
        // Roles of other languages: the SQL highlighter doesn't produce them.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// Colored SQL to show outside the editor (solutions, read-only examples).
    static func attributed(_ code: String, size: CGFloat = 12) -> AttributedString {
        editor.attributed(code, spans: SQLHighlighter.highlight(code), size: max(size, Theme.minimumSize))
    }
}

extension EditorLanguage {
    static let sql = EditorLanguage(
        editing: EditingStyle(indent: "  ", lineComment: "--", openers: ["("], splitsPairs: true),
        highlight: SQLHighlighter.highlight
    )

    /// The draft of an open exercise: SQL colored, a plain sentence with no color at all.
    static let sqlOrProse = EditorLanguage(editing: sql.editing) {
        SQLText.looksLikeSQL($0) ? SQLHighlighter.highlight($0) : []
    }
}
