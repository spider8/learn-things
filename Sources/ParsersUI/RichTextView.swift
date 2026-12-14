import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O texto dos guias com o tamanho, a cor e a fonte de quem chama, e o código com o realce de
/// TypeScript.
extension RichTextView {
    init(html: String, size: CGFloat = 15, color: Color = Theme.prose, design: Font.Design = .serif) {
        self.init(blocks: RichText.parse(html), size: size, color: color, design: design, style: Theme.richText) { CodeBlock(code: $0) }
    }
}

/// Código só para leitura, com realce.
struct CodeBlock: View {
    let code: String
    let spans: [HighlightSpan]
    var size: CGFloat = 12

    init(code: String, language: EditorLanguage = .typeScript, size: CGFloat = 12) {
        self.code = code
        spans = language.highlight(code)
        self.size = size
    }

    init(snippet: CodeSnippet, size: CGFloat = 12) {
        code = snippet.text
        spans = snippet.spans
        self.size = size
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(CodePalette.attributed(code, spans: spans, size: size))
                .textSelection(.enabled)
                .fixedSize()
                .padding(12)
        }
        .card(radius: Theme.insetRadius)
    }
}
