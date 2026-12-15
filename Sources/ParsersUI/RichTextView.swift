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

    /// A largura do maior trecho que não quebra, para a coluna de uma tabela: uma palavra, ou um
    /// `código` curto, cujos espaços o `RichTextView` troca por espaços que não quebram.
    static func minimumWidth(_ html: String, size: CGFloat, bold: Bool = false) -> CGFloat {
        let text = NSFont.systemFont(ofSize: max(size, Theme.minimumSize), weight: bold ? .semibold : .medium)
        let mono = NSFont.monospacedSystemFont(ofSize: max(size, Theme.minimumSize) * 0.84, weight: .regular)
        return RichText.parse(html).flatMap { block -> [RichInline] in
            switch block {
            case .paragraph(let runs), .heading(let runs, _): runs
            case .list(let items): items.flatMap { $0 }
            case .code: []
            }
        }
        .map { run in
            switch run {
            case .text(let s, _, _), .link(let s, _): FlexColumns.longestWord(s, font: text)
            case .code(let s): FlexColumns.longestWord(s.count <= 18 ? s.replacingOccurrences(of: " ", with: "_") : s, font: mono)
            }
        }
        .max().map { $0 + 4 } ?? 0 // a vírgula colada num `código` não desce sem ele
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

    /// A largura em que o código cabe sem rolar, com a margem da caixa.
    static func width(of code: String, size: CGFloat = 12, scale: CGFloat) -> CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize: max(size * scale, Theme.minimumSize), weight: .semibold)
        let line = code.split(separator: "\n").map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return line.rounded(.up) + 26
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
