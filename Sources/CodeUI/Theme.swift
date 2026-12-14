import AppKit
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
}

extension TokenPalette {
    /// `println!` e companhia no Rust; `nil`, `true` e `iota` no Go; `$nome` e `${...}` no shell.
    package static let macro = Color.adaptive(dark: 0xFF9F6B, light: 0xB4461A)
    package static let lifetime = Color.adaptive(dark: 0xF681B4, light: 0xB0336B)
    package static let attribute = Color.adaptive(dark: 0xA9B2C4, light: 0x5B6478)
    /// `len` e `append` no Go; `echo`, `read` e `local` no bash.
    package static let builtin = Color.adaptive(dark: 0x5DC9E2, light: 0x00758F)
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
struct ScreenHeader<Trailing: View>: View {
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
            Text(title).font(Theme.screenTitle).foregroundStyle(Theme.text).lineLimit(1)
            Text(subtitle)
                .font(.body)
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

/// Pílula de estado ("Resolvido", "3 de 13 testes"). Fica no conteúdo, então leva um
/// preenchimento tingido, e não vidro: o vidro é da camada dos controles.
package struct Pill: View {
    let text: String
    var color: Color = Theme.secondary
    var symbol: String?

    package init(text: String, color: Color = Theme.secondary, symbol: String? = nil) {
        self.text = text
        self.color = color
        self.symbol = symbol
    }

    package var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption.bold()) }
            Text(text)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .frame(height: 20)
        .background(color.opacity(0.16), in: .capsule)
    }
}

/// Tela ou painel sem conteúdo ainda: símbolo, uma linha de título e até três de explicação.
package struct EmptyState: View {
    let symbol: String
    let title: String
    let text: String

    package init(symbol: String, title: String, text: String) {
        self.symbol = symbol
        self.title = title
        self.text = text
    }

    package var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
            Text(LocalizedStringKey(text))
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 300)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// O Markdown dos cursos de programação: cada bloco de código vira um exemplo da linguagem do
/// curso, e um bloco `memoria` vira o desenho da memória.
extension MarkdownText {
    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { info, body, size in
            MarkdownExample(info: info, source: body, size: size)
        }
    }
}

/// Um bloco de código do Markdown, como o motor da linguagem decide que ele roda.
private struct MarkdownExample: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    let info: String
    let source: String
    let size: CGFloat

    var body: some View {
        let example = codeLanguage?.example(info: info, body: source)
            ?? .displayOnly(info: info, language: CodeExample.tags(info).first ?? "", body: source)
        if example.language == "memoria" {
            // Um desenho que não lê cai como código, com o erro em cima: o teste dos
            // capítulos não deixa isso chegar ao app, mas um autor vê na hora o que errou.
            switch Result(catching: { try MemoryDiagram(example.display, language: lang) }) {
            case .success(let diagram): MemoryDiagramView(diagram: diagram, size: size)
            case .failure(let error):
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("Invalid memory diagram: ", "Desenho de memória inválido: ") + String(describing: error)).foregroundStyle(Theme.fail)
                    CodeBlock(example: example, size: size)
                }
            }
        } else {
            CodeBlock(example: example, size: size)
        }
    }
}
