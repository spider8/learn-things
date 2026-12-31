import AppKit
import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

@MainActor
enum CodePalette {
    static let editor = EditorPalette(
        text: text, accent: NSColor(Theme.link), lineNumber: NSColor(Theme.tertiary),
        error: NSColor(Theme.fail), warning: NSColor(Theme.warn),
        errorWash: NSColor(Theme.failWash), focusWash: NSColor(Theme.linkWash),
        token: color
    )

    static func color(_ kind: HighlightKind) -> NSColor {
        switch kind {
        case .keyword: NSColor(TokenPalette.keyword)
        case .type: NSColor(TokenPalette.nonterminal)
        case .function: NSColor(TokenPalette.identifier)
        case .string, .terminal: NSColor(TokenPalette.string)
        case .number: NSColor(TokenPalette.number)
        case .comment: NSColor(TokenPalette.comment)
        case .regex, .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        case .ruleName: NSColor(TokenPalette.keyword)
        case .nonterminal: NSColor(TokenPalette.nonterminal)
        case .key: NSColor(TokenPalette.identifier)
        // Roles from other languages: the TypeScript and EBNF highlighters don't produce them.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// Colored text to show code outside the editor (solutions, values).
    static func attributed(_ code: String, spans: [HighlightSpan], size: CGFloat = 12) -> AttributedString {
        editor.attributed(code, spans: spans, size: size)
    }
}

extension EditorLanguage {
    private static let style = EditingStyle(indent: "  ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true, indentsByLevel: true)

    static let typeScript = EditorLanguage(editing: style, highlight: { TypeScriptHighlighter.highlight($0) })
    static func typeScript(_ completer: TypeScriptCompleter) -> EditorLanguage {
        EditorLanguage(editing: style, complete: { completer.complete($0, at: $1, requested: $2) }, highlight: typeScript.highlight)
    }
    static let ebnf = EditorLanguage(editing: style, highlight: Highlighter.ebnf)
}
