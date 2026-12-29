import AppKit
import CodeCore
import LearnCore
import LearnUI
import SwiftUI

@MainActor
package enum CodePalette {
    package static let editor = EditorPalette(
        text: text, accent: NSColor(Theme.link),
        lineNumber: NSColor.adaptive(dark: 0x98989D, light: 0x6E6E73, darkHC: 0xB0B0B5, lightHC: 0x545458),
        error: NSColor(Theme.fail), warning: NSColor(Theme.warn),
        gutter: NSColor(Theme.panel), gutterEdge: NSColor(Theme.hairline),
        token: color
    )

    static func color(_ kind: HighlightKind) -> NSColor {
        switch kind {
        case .keyword: NSColor(TokenPalette.keyword)
        case .type, .option: NSColor(TokenPalette.type)
        case .function, .command: NSColor(TokenPalette.identifier)
        case .macro, .constant, .variable: NSColor(TokenPalette.macro)
        case .builtin: NSColor(TokenPalette.builtin)
        case .string: NSColor(TokenPalette.string)
        case .number: NSColor(TokenPalette.number)
        case .comment: NSColor(TokenPalette.comment)
        case .lifetime: NSColor(TokenPalette.lifetime)
        case .attribute: NSColor(TokenPalette.attribute)
        case .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        // Papéis de outros cursos (gramáticas, SQL): nenhuma destas linguagens os produz.
        default: text
        }
    }

    static let text = NSColor(Theme.text)

    /// Código colorido para mostrar fora do editor: a solução, os exemplos dos capítulos. O `Text`
    /// do SwiftUI não segue as paradas de tabulação, então elas viram quatro espaços.
    package static func attributed(_ code: String, size: CGFloat, language: (any CodeLanguage)?) -> AttributedString {
        let code = code.replacingOccurrences(of: "\t", with: "    ")
        return editor.attributed(code, spans: language?.highlight(code) ?? [], size: size)
    }
}

extension EditorLanguage {
    package init(_ language: any CodeLanguage) {
        self.init(editing: language.editing, highlight: { language.highlight($0) })
    }
}
