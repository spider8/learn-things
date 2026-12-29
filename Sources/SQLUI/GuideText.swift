import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O texto dos guias (o `RichTextView` do LearnUI) na escala do texto do app, com o tamanho e a
/// cor de quem chama e o código com o realce de SQL. `size` é o tamanho na escala 1.
struct GuideText: View {
    @Environment(\.textScale) private var scale
    let blocks: [RichBlock]
    var size: CGFloat = 15
    var color: Color = Theme.prose
    var design: Font.Design = .serif
    var italic = false

    init(html: String, size: CGFloat = 15, color: Color = Theme.prose, design: Font.Design = .serif) {
        self.init(blocks: RichText.parse(html), size: size, color: color, design: design)
    }

    init(blocks: [RichBlock], size: CGFloat = 15, color: Color = Theme.prose, design: Font.Design = .serif, italic: Bool = false) {
        self.blocks = blocks
        self.size = size
        self.color = color
        self.design = design
        self.italic = italic
    }

    var body: some View {
        RichTextView(blocks: blocks, size: max(size * scale, Theme.minimumSize), color: color, design: design, italic: italic, style: Theme.richText) { CodeBlock(code: $0) }
    }

    /// O HTML curto (alternativas, termos) numa linha de texto. `size` já vem na escala.
    static func line(_ html: String, size: CGFloat, design: Font.Design = .serif, bold: Bool = false) -> AttributedString {
        var out = AttributedString()
        for block in RichText.parse(html) {
            guard case .paragraph(let runs) = block else { continue }
            if !out.characters.isEmpty { out += AttributedString("\n") }
            out += RichTextView.attributed(bold ? runs.map(\.bolded) : runs, size: size, design: design, bold: Theme.richText.bold)
        }
        return out.characters.isEmpty ? AttributedString(RichText.plain(html)) : out
    }
}

private extension RichInline {
    var bolded: RichInline {
        if case .text(let s, _, let italic) = self { .text(s, bold: true, italic: italic) } else { self }
    }
}

/// Código só para leitura, na escala do texto. SQL ganha realce; outras linguagens (shell,
/// texto) saem sem cor.
struct CodeBlock: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlighted
    let code: String
    var highlight = true
    /// Na escala 1.
    var size: CGFloat = 12
    /// Quebra a linha comprida, como o editor, em vez de encolher a letra e rolar.
    var wraps = false

    init(code: String, language: String = "sql", size: CGFloat = 12, wraps: Bool = false) {
        self.code = code
        highlight = language.isEmpty || language == "sql" || language == "plpgsql"
        self.size = size
        self.wraps = wraps
    }

    var body: some View {
        let fontSize = max(size * scale, Theme.minimumSize)
        Group {
            if wraps {
                Text(text(fontSize).highlighting(highlighted))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                CodeScroll(code, size: fontSize, colored: text)
            }
        }
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private func text(_ size: CGFloat) -> AttributedString { highlight ? CodePalette.attributed(code, size: size) : plain(size) }

    private func plain(_ fontSize: CGFloat) -> AttributedString {
        var a = AttributedString(code)
        a.font = .system(size: fontSize, design: .monospaced)
        a.foregroundColor = Theme.text
        return a
    }
}
