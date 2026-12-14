import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O texto dos guias com o tamanho e a cor de quem chama, e o código com o realce de SQL.
extension RichTextView {
    init(html: String, size: CGFloat = 15, color: Color = Theme.prose) {
        self.init(blocks: RichText.parse(html), size: size, color: color)
    }

    init(blocks: [RichBlock], size: CGFloat = 15, color: Color = Theme.prose, italic: Bool = false) {
        self.init(blocks: blocks, size: size, color: color, italic: italic, style: Theme.richText) { CodeBlock(code: $0) }
    }
}

/// Código só para leitura. SQL ganha realce; outras linguagens (shell, texto) saem sem cor.
struct CodeBlock: View {
    let code: String
    var highlight = true
    var size: CGFloat = 12

    init(code: String, language: String = "sql", size: CGFloat = 12) {
        self.code = code
        highlight = language.isEmpty || language == "sql" || language == "plpgsql"
        self.size = size
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(highlight ? CodePalette.attributed(code, size: size) : plain)
                .textSelection(.enabled)
                .fixedSize()
                .padding(12)
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private var plain: AttributedString {
        var a = AttributedString(code)
        a.font = .system(size: size, design: .monospaced)
        a.foregroundColor = Theme.text
        return a
    }
}
