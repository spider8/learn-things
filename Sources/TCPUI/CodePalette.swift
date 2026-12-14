import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TCPCore

@MainActor
enum CodePalette {
    static let editor = EditorPalette(
        text: text, accent: NSColor(Theme.link), lineNumber: NSColor(Theme.tertiary),
        error: NSColor(Theme.fail), warning: NSColor(Theme.warn),
        gutter: NSColor(Theme.panel), gutterEdge: NSColor(Theme.hairline),
        token: color
    )

    static func color(_ kind: HighlightKind) -> NSColor {
        switch kind {
        case .keyword: NSColor(TokenPalette.keyword)
        case .type: NSColor(TokenPalette.type)
        case .function, .key: NSColor(TokenPalette.identifier)
        case .string: NSColor(TokenPalette.string)
        case .number: NSColor(TokenPalette.number)
        case .comment: NSColor(TokenPalette.comment)
        case .regex, .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        // Other languages' roles: the TypeScript highlighter never produces them.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// TypeScript colorido para mostrar fora do editor, como a solução.
    static func attributed(_ code: String, size: CGFloat) -> AttributedString {
        editor.attributed(code, spans: TypeScriptHighlighter.highlight(code), size: size)
    }
}

extension EditorLanguage {
    static let typeScript = EditorLanguage(
        editing: EditingStyle(indent: "  ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true),
        highlight: { TypeScriptHighlighter.highlight($0) }
    )
}
