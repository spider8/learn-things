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

/// Pílula de estado ("Resolvido", "3 de 13 testes"). Fica no conteúdo, então leva um
/// preenchimento tingido, e não vidro: o vidro é da camada dos controles. O texto fica em
/// `Theme.text` (>= 10:1 nos dois temas) com o ícone ou ponto levando a cor semântica.
package struct Pill: View {
    @Environment(\.textScale) private var scale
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
            if let symbol {
                Image(systemName: symbol)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .bold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(text)
                .foregroundStyle(Theme.text)
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
        .monospacedDigit()
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 22)
        .background(color.opacity(0.13), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.24), lineWidth: 1))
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
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Divisor vertical com proporção inicial configurável (em vez do 50/50 forçado do `VSplitView`)
/// e alça visível com cursor de redimensionamento. Duplo clique volta à proporção padrão.
package struct VerticalSplit<Top: View, Bottom: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let initialFraction: CGFloat
    let idealTopHeight: CGFloat?
    let maxTopFraction: CGFloat
    let minTop: CGFloat
    let minBottom: CGFloat
    let top: Top
    let bottom: Bottom

    @State private var customFraction: CGFloat?
    @State private var dragStartTop: CGFloat?
    @State private var hoveringDivider = false
    @State private var dragging = false
    @State private var cursorPushed = false

    private let dividerHeight: CGFloat = 9

    package init(
        initialFraction: CGFloat = 0.62,
        idealTopHeight: CGFloat? = nil,
        maxTopFraction: CGFloat = 0.72,
        minTop: CGFloat = 160,
        minBottom: CGFloat = 180,
        @ViewBuilder top: () -> Top,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.initialFraction = initialFraction
        self.idealTopHeight = idealTopHeight
        self.maxTopFraction = maxTopFraction
        self.minTop = minTop
        self.minBottom = minBottom
        self.top = top()
        self.bottom = bottom()
    }

    package var body: some View {
        GeometryReader { geo in
            let available = max(geo.size.height - dividerHeight, minTop + minBottom)
            let topH = resolvedTopHeight(available: available)
            let bottomH = max(geo.size.height - dividerHeight - topH, 0)
            VStack(spacing: 0) {
                top
                    .frame(maxWidth: .infinity)
                    .frame(height: topH)
                    .clipped()
                divider(available: available, currentTop: topH)
                bottom
                    .frame(maxWidth: .infinity)
                    .frame(height: bottomH)
                    .clipped()
            }
        }
        .onDisappear { setResizeCursor(false) }
    }

    private func resolvedTopHeight(available: CGFloat) -> CGFloat {
        let maxTop = max(minTop, available - minBottom)
        if let customFraction {
            return min(max(available * customFraction, minTop), maxTop)
        }
        if let idealTopHeight {
            let cap = min(maxTop, max(minTop, available * maxTopFraction))
            return min(max(idealTopHeight, minTop), cap)
        }
        return min(max(available * initialFraction, minTop), maxTop)
    }

    private func divider(available: CGFloat, currentTop: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            Capsule()
                .fill(Theme.tertiary.opacity(hoveringDivider || dragging ? 0.85 : 0.45))
                .frame(width: 36, height: 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: dividerHeight)
        .background(Theme.panel.opacity(0.35))
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveringDivider = hovering
            setResizeCursor(hovering || dragging)
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if dragStartTop == nil {
                        dragStartTop = currentTop
                        dragging = true
                        setResizeCursor(true)
                    }
                    let start = dragStartTop ?? currentTop
                    let maxTop = max(minTop, available - minBottom)
                    let clamped = min(max(start + value.translation.height, minTop), maxTop)
                    customFraction = available > 0 ? clamped / available : initialFraction
                }
                .onEnded { _ in
                    dragStartTop = nil
                    dragging = false
                    setResizeCursor(hoveringDivider)
                }
        )
        .onTapGesture(count: 2) {
            if reduceMotion {
                customFraction = nil
            } else {
                withAnimation(.easeOut(duration: 0.18)) { customFraction = nil }
            }
        }
        .accessibilityHidden(true)
    }

    private func setResizeCursor(_ active: Bool) {
        if active, !cursorPushed {
            NSCursor.resizeUpDown.push()
            cursorPushed = true
        } else if !active, cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }
    }
}

/// Rolagem horizontal que respeita o indicador do sistema e mostra esmaecimento na borda direita
/// apenas quando o conteúdo realmente ultrapassa a largura visível.
struct OverflowHorizontalScroll<Content: View>: View {
    let content: Content
    @State private var viewportWidth: CGFloat = 0
    @State private var contentWidth: CGFloat = 0

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var overflows: Bool {
        viewportWidth > 0 && contentWidth > viewportWidth + 2
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        .overlay(alignment: .trailing) {
            if overflows {
                Color.clear
                    .frame(width: 22)
                    .horizontalScrollCue(width: 22)
                    .allowsHitTesting(false)
            }
        }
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
struct MarkdownExample: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    let info: String
    let source: String
    let size: CGFloat
    /// Num capítulo, a largura que o bloco tem mesmo com pouco conteúdo; além dela, ele cresce até
    /// onde o conteúdo pede. Sem ela, o bloco ocupa a largura que houver.
    var minimumWidth: CGFloat?

    var body: some View {
        let example = codeLanguage?.example(info: info, body: source)
            ?? .displayOnly(info: info, language: CodeExample.tags(info).first ?? "", body: source)
        if example.language == "memoria" {
            // Um desenho que não lê cai como código, com o erro em cima: o teste dos
            // capítulos não deixa isso chegar ao app, mas um autor vê na hora o que errou.
            switch Result(catching: { try MemoryDiagram(example.display, language: lang) }) {
            case .success(let diagram): MemoryDiagramView(diagram: diagram, size: size, minimumWidth: minimumWidth)
            case .failure(let error):
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("Invalid memory diagram: ", "Desenho de memória inválido: ") + String(describing: error)).foregroundStyle(Theme.fail)
                    CodeBlock(example: example, size: size)
                }
            }
        } else if let minimumWidth {
            CodeBlock(example: example, size: size).wideBlock(minimum: minimumWidth)
        } else {
            CodeBlock(example: example, size: size)
        }
    }
}
