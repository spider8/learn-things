import AppKit
import LearnCore
import LearnUI
import SwiftUI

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
        case .identifier: NSColor(Theme.text)
        case .parameter, .constant: NSColor(TokenPalette.number)
        case .regex, .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        // Papéis de outras linguagens: nenhum realce usado aqui os produz.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// TypeScript colorido para mostrar fora do editor, como a solução.
    static func attributed(_ code: String, size: CGFloat) -> AttributedString {
        attributed(code, language: "ts", size: size)
    }

    /// Um bloco cercado, na linguagem que as crases dizem. `text` e `console` saem sem cor: são saída
    /// de programa, mensagem ou gramática.
    static func attributed(_ code: String, language: String, size: CGFloat) -> AttributedString {
        editor.attributed(code, spans: spans(code, language: language), size: size)
    }

    static func spans(_ code: String, language: String) -> [HighlightSpan] {
        switch language {
        case "ts": TypeScriptHighlighter.highlight(code)
        case "sql": SQLHighlighter.highlight(code)
        case "html", "svg": MarkupHighlighter.markup(code)
        case "css": MarkupHighlighter.css(code)
        default: []
        }
    }
}

extension EditorLanguage {
    static func typeScript(_ completer: TypeScriptCompleter) -> EditorLanguage {
        EditorLanguage(
            editing: EditingStyle(indent: "  ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true, indentsByLevel: true),
            complete: { completer.complete($0, at: $1, requested: $2) },
            highlight: { TypeScriptHighlighter.highlight($0) }
        )
    }
}
