import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// O que o tema dos cursos de programação tem de seu; o comum está no `Theme` do LearnUI. A cor
/// da marca de cada curso é a do `CourseID`.
extension Theme {
    /// Tinta dos botões principais: a cor de destaque escolhida nos Ajustes do Sistema.
    package static let accent = Color.accentColor
    package static let screenTitle = Font.title.bold()
    package static func screenTitle(_ scale: CGFloat) -> Font {
        Theme.scaled(22, scale: scale, maxFactor: 1.4, weight: .bold)
    }
}

extension TokenPalette {
    /// `println!` e companhia no Rust; `nil`, `true` e `iota` no Go; `$nome` e `${...}` no shell.
    /// Separado em matiz e luminosidade de `number` (#945200) para leitura daltônica.
    package static let macro = Color.adaptive(dark: 0xFF9F6B, light: 0xA33A12)
    /// Separado de `op` (#B02767) para distinguir lifetimes de operadores.
    package static let lifetime = Color.adaptive(dark: 0xE39BFF, light: 0x8F2D8C)
    package static let attribute = Color.adaptive(dark: 0xA9B2C4, light: 0x52607A)
    /// `len` e `append` no Go; `echo`, `read` e `local` no bash.
    package static let builtin = Color.adaptive(dark: 0x5DC9E2, light: 0x00758F)
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    /// Abaixo desta largura o título e os controles não cabem lado a lado.
    var stacksBelow: CGFloat = 0
    @ViewBuilder var trailing: Trailing

    @State private var width = CGFloat.infinity

    // A escolha sai da largura medida, e não de um ViewThatFits: numa tela que não rola ele mede a
    // altura mínima com uma variante e desenha a outra, e a tela passa do tamanho da janela.
    var body: some View {
        let stacked = width < stacksBelow
        Group {
            if stacked {
                VStack(alignment: .trailing, spacing: 8) {
                    titles(lines: 2).frame(maxWidth: .infinity, alignment: .leading)
                    trailing.environment(\.headerIsStacked, true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    titles(lines: 3)
                    Spacer(minLength: 0)
                    trailing
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func titles(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle(scale)).foregroundStyle(Theme.text).lineLimit(1)
            Text(subtitle)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .lineLimit(lines)
                .help(subtitle)
        }
    }
}

extension EnvironmentValues {
    /// A linguagem do curso aberto: monta os exemplos dos capítulos e pinta o código.
    @Entry package var codeLanguage: (any CodeLanguage)?

    /// Os controles do cabeçalho estão embaixo do título, numa coluna estreita, e ficam pequenos
    /// para a tela caber na altura mínima da janela.
    @Entry var headerIsStacked = false
}

/// O nome de um arquivo entre rótulos em caixa alta: na fonte deles, mas com as letras como são no
/// disco, porque `JPG` e `jpg` são nomes diferentes.
struct FileName: View {
    @Environment(\.textScale) private var scale
    let name: String
    let color: Color

    init(_ name: String, color: Color = Theme.secondary) {
        self.name = name
        self.color = color
    }

    var body: some View {
        Text(name)
            .font(Theme.label(10.5, scale: scale))
            .foregroundStyle(color)
    }
}

/// Um resultado e os botões do que fazer com ele: ao lado enquanto o texto tem uma largura boa de ler,
/// embaixo quando não. Os botões nunca encurtam.
struct ResultRow<Content: View, Actions: View>: View {
    @Environment(\.textScale) private var scale
    /// A largura, na escala 1, de que o texto precisa ao lado dos botões.
    let textWidth: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                content.frame(idealWidth: textWidth * min(scale, 1.45), maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { actions }.fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                content.frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { actions }.fixedSize()
            }
        }
    }
}

/// Tela ou painel sem conteúdo ainda: símbolo, uma linha de título e até três de explicação.
package struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let text: String

    package init(symbol: String, title: String, text: String) {
        self.symbol = symbol
        self.title = title
        self.text = text
    }

    package var body: some View {
        // Num painel baixo ou estreito a explicação não cabe: rola, em vez de sair com reticências.
        ViewThatFits(in: .vertical) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { content.frame(maxWidth: .infinity) }.verticalScrollFade()
        }
        .accessibilityElement(children: .combine)
    }

    private var content: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: max(26 * min(scale, 1.35), 24)))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(LocalizedStringKey(text))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: min(340 * min(scale, 1.3), 460))
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
    }
}

/// Rolagem horizontal com a borda esmaecida enquanto há mais conteúdo para lá.
struct OverflowHorizontalScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(.horizontal) { content }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .horizontalScrollFade()
    }
}

/// O Markdown dos cursos de programação: cada bloco de código vira um exemplo da linguagem do
/// curso, e os blocos `figure`, `memoria`, `cola`, `pastas` e `alinhamento` viram desenhos.
extension MarkdownText {
    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { info, body, size in
            MarkdownExample(info: info, source: body, size: size)
        }
    }
}

/// Um bloco de código do Markdown, como o motor da linguagem decide que ele roda.
struct MarkdownExample: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.courseFigures) private var figures
    let info: String
    let source: String
    let size: CGFloat
    /// Num capítulo, a largura que o bloco tem mesmo com pouco conteúdo; além dela, ele cresce até
    /// onde o conteúdo pede. Sem ela, o bloco ocupa a largura que houver.
    var minimumWidth: CGFloat?

    var body: some View {
        if let id = CourseFigures.id(fence: info), let drawing = figures?.draw(id) {
            wide(FigureCard(drawing, caption: source, size: size))
        } else {
            block
        }
    }

    @ViewBuilder private var block: some View {
        let example = codeLanguage?.example(info: info, body: source)
            ?? .displayOnly(info: info, language: CodeExample.tags(info).first ?? "", body: source)
        switch example.language {
        case "memoria":
            drawing(example) { try MemoryDiagram($0, language: lang) } view: {
                MemoryDiagramView(diagram: $0, size: size, minimumWidth: minimumWidth)
            }
        case "cola":
            drawing(example) { try CheatSheet($0, language: lang) } view: { wide(CheatSheetView(sheet: $0, size: size)) }
        case "pastas":
            drawing(example) { try FolderTree($0, language: lang) } view: { wide(FolderTreeView(tree: $0, size: size)) }
        case "alinhamento":
            drawing(example) { try StructLayout.parse($0, language: lang) } view: { wide(StructLayoutView(structs: $0, size: size)) }
        default:
            // Outro código, outra saída.
            wide(CodeBlock(example: example, size: size).id(example))
        }
    }

    @ViewBuilder private func wide(_ content: some View) -> some View {
        if let minimumWidth { content.wideBlock(minimum: minimumWidth) } else { content }
    }

    /// Um desenho que não lê cai como código, com o erro em cima: o teste dos capítulos não deixa
    /// isso chegar ao app, mas um autor vê na hora o que errou.
    @ViewBuilder private func drawing<Drawing>(
        _ example: CodeExample, read: (String) throws -> Drawing, @ViewBuilder view: (Drawing) -> some View
    ) -> some View {
        switch Result(catching: { try read(example.display) }) {
        case .success(let drawing): view(drawing)
        case .failure(let error):
            VStack(alignment: .leading, spacing: 6) {
                Text(lang.t("Invalid \(example.language) block: ", "Bloco \(example.language) inválido: ") + String(describing: error))
                    .foregroundStyle(Theme.fail)
                CodeBlock(example: example, size: size)
            }
        }
    }
}

extension String {
    /// A palavra de uma regra como código. Algumas são frases ("a segunda chamada de enfatizar"), que
    /// ficam como texto.
    var ruleMarkdown: String { contains(/\s(a|de|em|com|of|in|with|to)\s/) ? self : "`\(self)`" }

    /// Só os trechos entre crases mudam: o tamanho e a cor são os do `Text`.
    var inlineMarkdown: AttributedString {
        guard var out = try? AttributedString(markdown: self, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) else {
            return AttributedString(self)
        }
        MarkdownText.glueCode(&out, joinsCode: false)
        for run in out.runs where run.inlinePresentationIntent?.contains(.code) == true { out[run.range].backgroundColor = Theme.inlineCode }
        return out
    }
}
