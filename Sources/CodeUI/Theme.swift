import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Cores e tipos dos cursos de programação. Cada cor tem versão clara, escura e de alto
/// contraste; os textos passam de 4,5:1 sobre o fundo da janela e dos cartões nas duas aparências.
/// A cor da marca de cada curso é a do `CourseID`.
package enum Theme {
    package static let text = Color.adaptive(dark: 0xECECEE, light: 0x1D1D1F, darkHC: 0xFFFFFF, lightHC: 0x000000)
    package static let prose = Color.adaptive(dark: 0xE4E4E6, light: 0x2C2C2E, darkHC: 0xFFFFFF, lightHC: 0x000000)
    package static let secondary = Color.adaptive(dark: 0xB0B0B5, light: 0x636366, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
    /// Para o que acompanha um texto principal: unidades, separadores, números de linha.
    package static let tertiary = Color.adaptive(dark: 0x98989D, light: 0x7A7A80, darkHC: 0xB0B0B5, lightHC: 0x545458)
    package static let link = Color.adaptive(dark: 0x7DB2FF, light: 0x0058C7, darkHC: 0xA8CBFF, lightHC: 0x003F99)
    /// Tinta dos botões principais: a cor de destaque escolhida nos Ajustes do Sistema.
    package static let accent = Color.accentColor
    /// Fundo do editor e da margem de números.
    package static let panel = Color.adaptive(dark: 0x1A1A1C, light: 0xFFFFFF)
    package static let panelRaised = Color.adaptive(dark: 0x2A2A2D, light: 0xF2F2F7)
    package static let cardRadius: CGFloat = 14
    package static let innerRadius: CGFloat = 10
    /// Linhas selecionadas, etiquetas e barras: o menor canto do app.
    package static let rowRadius: CGFloat = 6
    /// Fundos que podem cair no painel translúcido: um véu, e não uma cor opaca.
    package static let fill = Color(nsColor: .veil(0.05, highContrast: 0.1))
    package static let selection = Color(nsColor: .veil(0.09, highContrast: 0.18))
    package static let hairline = Color(nsColor: .veil(0.08, highContrast: 0.35))
    package static let inlineCode = Color(nsColor: .veil(0.09, highContrast: 0.16))
    package static let pass = Color.adaptive(dark: 0x5BC98A, light: 0x1A7A43, darkHC: 0x7DDCA4, lightHC: 0x0F5C30)
    package static let fail = Color.adaptive(dark: 0xFF847D, light: 0xC4302B, darkHC: 0xFFA19B, lightHC: 0x9E1F1A)
    package static let warn = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800, darkHC: 0xFFC97F, lightHC: 0x7A4500)
    /// Trilho opaco de barras e medidores, por baixo da parte preenchida.
    package static let track = Color.adaptive(dark: 0x232325, light: 0xE3E3E8, darkHC: 0x101012, lightHC: 0xC7C7CC)

    package static let screenTitle = Font.title.bold()
    /// O título de um capítulo e o das Boas-vindas.
    package static func display(_ scale: CGFloat = 1) -> Font { .system(size: 32 * scale, weight: .bold) }
    /// O título no alto do painel da direita.
    package static let panelTitle = Font.system(size: 20, weight: .bold)
    /// O menor corpo de texto do app: 10 pt é o mínimo do macOS.
    package static let minimumSize: CGFloat = 10

    /// Rótulo em caixa alta e monoespaçado ("CAMADAS", "EMISSOR").
    package static func label(_ size: CGFloat = 10) -> Font {
        .system(size: max(size, minimumSize), weight: .semibold, design: .monospaced)
    }
}

/// Cores do código: as do Parsers no escuro, e uma versão para o fundo branco. Cada papel tem a
/// mesma cor em todos os cursos; cada linguagem só usa os papéis que o realce dela produz.
package enum TokenPalette {
    package static let keyword = Color.adaptive(dark: 0xBEA4FF, light: 0x7B3FC4)
    package static let string = Color.adaptive(dark: 0x8FD49A, light: 0x2E7D32)
    package static let number = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800)
    /// `|`, `>`, `&&`, `$(`, `+=`.
    package static let op = Color.adaptive(dark: 0xF681B4, light: 0xB0336B)
    /// Funções e programas: `grep`, `sed`, `awk` no shell.
    package static let identifier = Color.adaptive(dark: 0x86AEFF, light: 0x1F5FBF)
    package static let punctuation = Color.adaptive(dark: 0xA9B2C4, light: 0x5B6478)
    /// Tipos, e as opções `-n`, `--count` no shell.
    package static let type = Color.adaptive(dark: 0x58D3C4, light: 0x0B7A6E)
    /// `println!` e companhia no Rust; `nil`, `true` e `iota` no Go; `$nome` e `${...}` no shell.
    package static let macro = Color.adaptive(dark: 0xFF9F6B, light: 0xB4461A)
    package static let lifetime = Color.adaptive(dark: 0xF681B4, light: 0xB0336B)
    package static let attribute = Color.adaptive(dark: 0xA9B2C4, light: 0x5B6478)
    /// `len` e `append` no Go; `echo`, `read` e `local` no bash.
    package static let builtin = Color.adaptive(dark: 0x5DC9E2, light: 0x00758F)
}

package struct LabelText: View {
    let text: String
    var color: Color = Theme.secondary

    package init(_ text: String, color: Color = Theme.secondary) {
        self.text = text
        self.color = color
    }

    package var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label())
            .tracking(1.2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

/// Barra flutuante de ações: botões em vidro num só contêiner, para o vidro se fundir quando
/// eles ficam próximos.
struct ActionBar<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        GlassEffectContainer(spacing: spacing) {
            HStack(spacing: spacing) { content }
        }
    }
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

extension View {
    /// Cartão do conteúdo: véu e fio de borda, sem vidro (o vidro fica para a camada de controles).
    package func card(radius: CGFloat = Theme.cardRadius, fill: Color = Theme.fill) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape).overlay(shape.strokeBorder(Theme.hairline))
    }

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

/// Atalho exibido ao lado do rótulo de um botão.
package struct KeyHint: View {
    let keys: String

    package init(keys: String) { self.keys = keys }

    package var body: some View {
        Text(keys)
            .font(.subheadline)
            .opacity(0.85)
    }
}

/// O Markdown dos enunciados e dicas: parágrafos separados por linha em branco, `código` e
/// **negrito**.
package struct MarkdownText: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    private let blocks: [Block]
    private let baseSize: CGFloat
    private let color: Color
    private let design: Font.Design
    /// Entrelinha, em fração do corpo.
    private let leading: CGFloat

    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        blocks = Self.blocks(text)
        baseSize = size
        self.color = color
        self.design = design
        self.leading = leading
    }

    enum Block: Hashable {
        case paragraph(String)
        case heading(String)
        case list([String])
        /// Um bloco de código, como veio: o motor da linguagem decide como ele roda.
        case code(info: String, body: String)
        /// Uma nota destacada, escrita com `> ` no começo das linhas.
        case note(String)
    }

    private var size: CGFloat { baseSize * scale }

    package var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                view(block).padding(.top, gap(before: i))
            }
        }
        .textSelection(.enabled)
    }

    /// O espaço acima de cada bloco. O título fica mais perto do texto que ele abre do que do
    /// que veio antes, e o vão entre parágrafos é a entrelinha mais meia linha: com menos que
    /// isso, um parágrafo novo se confunde com uma linha nova.
    private func gap(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        if case .heading = blocks[index] { return size * 1.9 }
        if case .heading = blocks[index - 1] { return size * 0.55 }
        return size * (leading + 0.7)
    }

    @ViewBuilder private func view(_ block: Block) -> some View {
        switch block {
        case .paragraph(let text):
            prose(text)
        case .heading(let text):
            Text(text)
                .font(.system(size: size * 1.2, weight: .bold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .id(text)
        case .list(let items):
            VStack(alignment: .leading, spacing: size * (leading + 0.2)) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•")
                            .font(.system(size: size, design: design))
                            .foregroundStyle(Theme.secondary)
                            .accessibilityHidden(true)
                        prose(item)
                    }
                }
            }
        case .code(let info, let body):
            let example = codeLanguage?.example(info: info, body: body)
                ?? .displayOnly(info: info, language: CodeExample.tags(info).first ?? "", body: body)
            if example.language == "memoria" {
                // Um desenho que não lê cai como código, com o erro em cima: o teste dos
                // capítulos não deixa isso chegar ao app, mas um autor vê na hora o que errou.
                switch Result(catching: { try MemoryDiagram(example.display) }) {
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
        case .note(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "lightbulb")
                    .font(.system(size: size * 0.85))
                    .foregroundStyle(Theme.warn)
                    .accessibilityHidden(true)
                prose(text)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.warn.opacity(0.07))
        }
    }

    private func prose(_ text: String) -> some View {
        Text(Self.attributed(text, size: size, design: design))
            .foregroundStyle(color)
            .lineSpacing(size * leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Divide o texto em blocos: linhas em branco separam parágrafos, e dentro de um bloco de
    /// código nada é interpretado.
    static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var items: [String] = []
        var note: [String] = []
        var code: (info: String, lines: [String])?

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            if !items.isEmpty { blocks.append(.list(items)) }
            if !note.isEmpty { blocks.append(.note(note.joined(separator: " "))) }
            paragraph = []
            items = []
            note = []
        }

        for line in text.components(separatedBy: "\n") {
            if let open = code {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    blocks.append(.code(info: open.info, body: open.lines.joined(separator: "\n")))
                    code = nil
                } else {
                    code = (open.info, open.lines + [line])
                }
                continue
            }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                flush()
                code = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            } else if trimmed.isEmpty {
                flush()
            } else if trimmed.hasPrefix("## ") {
                flush()
                blocks.append(.heading(String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix(">") {
                if !paragraph.isEmpty || !items.isEmpty { flush() }
                note.append(trimmed.dropFirst().trimmingCharacters(in: .whitespaces))
            } else if trimmed.hasPrefix("- ") {
                if !paragraph.isEmpty || !note.isEmpty { flush() }
                items.append(String(trimmed.dropFirst(2)))
            } else if !items.isEmpty, line.hasPrefix("  ") {
                items[items.count - 1] += " " + trimmed
            } else {
                if !items.isEmpty || !note.isEmpty { flush() }
                paragraph.append(trimmed)
            }
        }
        if let code { blocks.append(.code(info: code.info, body: code.lines.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    static func attributed(_ markdown: String, size: CGFloat, design: Font.Design = .default) -> AttributedString {
        var out = (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        out.font = .system(size: size, design: design)
        for run in out.runs {
            guard let intent = run.inlinePresentationIntent else { continue }
            if intent.contains(.code) {
                // O monoespaçado parece maior que a serifada no mesmo corpo.
                out[run.range].font = .system(size: size * (design == .serif ? 0.84 : 0.9), design: .monospaced)
                out[run.range].backgroundColor = Theme.inlineCode
                out[run.range].foregroundColor = Theme.text
            } else if intent.contains(.stronglyEmphasized) {
                out[run.range].font = .system(size: size, weight: .semibold, design: design)
                out[run.range].foregroundColor = Theme.text
            } else if intent.contains(.emphasized) {
                out[run.range].font = .system(size: size, design: design).italic()
            }
        }
        return out
    }
}

