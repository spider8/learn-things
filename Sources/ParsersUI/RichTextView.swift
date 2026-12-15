import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O HTML dos guias com o tamanho, a cor e a fonte de quem chama, na escala do texto (⌘+), e o
/// código com o realce de TypeScript.
struct GuideText: View {
    @Environment(\.textScale) private var scale
    let html: String
    var size: CGFloat = 15
    var color: Color = Theme.prose
    var design: Font.Design = .serif

    var body: some View {
        RichTextView(blocks: RichText.parse(html), size: max(size * scale, Theme.minimumSize), color: color, design: design, style: Theme.richText) {
            CodeBlock(code: $0)
        }
    }
}

/// Código só para leitura, com realce, na escala do texto.
struct CodeBlock: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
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

    @State private var containerWidth: CGFloat = 0
    @State private var contentWidth: CGFloat = 0

    var body: some View {
        let overflows = containerWidth > 0 && contentWidth > containerWidth + 1
        ScrollView(.horizontal) {
            Text(CodePalette.attributed(code, spans: spans, size: max(size * scale, Theme.minimumSize)).highlighting(highlight))
                .textSelection(.enabled)
                .fixedSize()
                .padding(12)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
        .overlay {
            if overflows {
                Color.clear.horizontalScrollCue().allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.insetRadius, style: .continuous))
        .card(radius: Theme.insetRadius)
    }
}

extension View {
    /// Mantém o texto de dentro no tamanho de sempre, qualquer que seja a escala: os diagramas
    /// e a bancada têm medidas fixas, e o texto deles foi desenhado nelas.
    func fixedTextScale() -> some View {
        environment(\.textScale, 1)
    }
}
