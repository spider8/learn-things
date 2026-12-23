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
        // Papéis de outras linguagens: o realce de SQL não os produz.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// SQL colorido para mostrar fora do editor (soluções, exemplos só de leitura).
    static func attributed(_ code: String, size: CGFloat = 12) -> AttributedString {
        editor.attributed(code, spans: SQLHighlighter.highlight(code), size: max(size, Theme.minimumSize))
    }
}

extension EditorLanguage {
    static let sql = EditorLanguage(
        editing: EditingStyle(indent: "  ", lineComment: "--", openers: ["("], splitsPairs: true),
        highlight: SQLHighlighter.highlight
    )

    /// O rascunho de um exercício aberto: SQL colorido, frase comum sem cor nenhuma.
    static let sqlOrProse = EditorLanguage(editing: sql.editing) {
        SQLText.looksLikeSQL($0) ? SQLHighlighter.highlight($0) : []
    }
}
