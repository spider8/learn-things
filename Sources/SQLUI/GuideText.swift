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
    var italic = false

    init(html: String, size: CGFloat = 15, color: Color = Theme.prose) {
        self.init(blocks: RichText.parse(html), size: size, color: color)
    }

    init(blocks: [RichBlock], size: CGFloat = 15, color: Color = Theme.prose, italic: Bool = false) {
        self.blocks = blocks
        self.size = size
        self.color = color
        self.italic = italic
    }

    var body: some View {
        RichTextView(blocks: blocks, size: size * scale, color: color, italic: italic, style: Theme.richText) { CodeBlock(code: $0) }
    }
}

/// Código só para leitura, na escala do texto. SQL ganha realce; outras linguagens (shell,
/// texto) saem sem cor.
struct CodeBlock: View {
    @Environment(\.textScale) private var scale
    let code: String
    var highlight = true
    /// Na escala 1.
    var size: CGFloat = 12

    init(code: String, language: String = "sql", size: CGFloat = 12) {
        self.code = code
        highlight = language.isEmpty || language == "sql" || language == "plpgsql"
        self.size = size
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(highlight ? CodePalette.attributed(code, size: size * scale) : plain)
                .textSelection(.enabled)
                .fixedSize()
                .padding(12)
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private var plain: AttributedString {
        var a = AttributedString(code)
        a.font = .system(size: size * scale, design: .monospaced)
        a.foregroundColor = Theme.text
        return a
    }
}
