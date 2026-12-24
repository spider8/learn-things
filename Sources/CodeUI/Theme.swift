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
    let text: AttributedString
    var color: Color = Theme.secondary
    var symbol: String?

    package init(text: String, color: Color = Theme.secondary, symbol: String? = nil) {
        self.text = AttributedString(text)
        self.color = color
        self.symbol = symbol
    }

    /// Com um trecho de código entre crases.
    init(markdown: String, color: Color, symbol: String) {
        text = markdown.inlineMarkdown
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

/// O editor e o que ele produz, com um divisor arrastável: um embaixo do outro ou, quando a largura
/// sobra (ou a altura falta), lado a lado. As duas partes são as mesmas nas duas formas, então
/// alargar a janela não perde o cursor nem a rolagem do editor. Duplo clique no divisor volta à
/// proporção padrão.
package struct AdaptiveSplit<First: View, Second: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let sideBySideFrom: CGFloat
    let stacked: Share
    let sideBySide: Share
    let first: First
    let second: Second

    /// Quanto do comprimento vai para a primeira parte.
    package struct Share {
        var fraction: CGFloat
        /// O comprimento de que a primeira parte precisa; `fraction` vira o teto.
        var ideal: CGFloat?
        var minFirst: CGFloat
        var minSecond: CGFloat

        package init(_ fraction: CGFloat, ideal: CGFloat? = nil, minFirst: CGFloat, minSecond: CGFloat) {
            self.fraction = fraction
            self.ideal = ideal
            self.minFirst = minFirst
            self.minSecond = minSecond
        }

        func first(of available: CGFloat, custom: CGFloat?) -> CGFloat {
            let wanted = custom.map { available * $0 } ?? min(ideal ?? .infinity, available * fraction)
            return min(max(wanted, minFirst), max(minFirst, available - minSecond))
        }
    }

    @State private var customStacked: CGFloat?
    @State private var customSide: CGFloat?
    @State private var dragStart: CGFloat?
    @State private var hoveringDivider = false
    @State private var dragging = false
    @State private var pushedCursor = false

    private let dividerSize: CGFloat = 9

    /// - sideBySideFrom: a largura, na escala 1 do texto, em que as partes ficam lado a lado; 0 as
    ///   deixa sempre assim.
    package init(
        sideBySideFrom: CGFloat = 1500,
        stacked: Share = Share(0.62, minFirst: 160, minSecond: 180),
        sideBySide: Share = Share(0.54, minFirst: 360, minSecond: 480),
        @ViewBuilder first: () -> First,
        @ViewBuilder second: () -> Second
    ) {
        self.sideBySideFrom = sideBySideFrom
        self.stacked = stacked
        self.sideBySide = sideBySide
        self.first = first()
        self.second = second()
    }

    package var body: some View {
        GeometryReader { geo in
            let side = isSideBySide(geo.size)
            let length = (side ? geo.size.width : geo.size.height) - dividerSize
            let share = side ? sideBySide : stacked
            let available = max(length, share.minFirst + share.minSecond)
            let firstLength = share.first(of: available, custom: side ? customSide : customStacked)
            let secondLength = max(length - firstLength, 0)
            let layout = side ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                first
                    .frame(width: side ? firstLength : geo.size.width, height: side ? geo.size.height : firstLength)
                    .clipped()
                divider(side: side, share: share, available: available, current: firstLength)
                second
                    .frame(width: side ? secondLength : geo.size.width, height: side ? geo.size.height : secondLength)
                    .clipped()
            }
        }
        .onDisappear { setResizeCursor(nil) }
    }

    /// Numa janela baixa e larga, empilhar deixa cada parte com poucas linhas e sobra ao lado.
    private func isSideBySide(_ size: CGSize) -> Bool {
        let threshold = sideBySideFrom * min(scale, 1.3)
        return size.width >= threshold || (size.height < 660 && size.width >= min(threshold, 1200 * min(scale, 1.3)))
    }

    private func divider(side: Bool, share: Share, available: CGFloat, current: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(Theme.hairline).frame(width: side ? 1 : nil, height: side ? nil : 1)
            Capsule()
                .fill(Theme.tertiary.opacity(hoveringDivider || dragging ? 0.85 : 0.45))
                .frame(width: side ? 4 : 36, height: side ? 36 : 4)
        }
        .frame(width: side ? dividerSize : nil, height: side ? nil : dividerSize)
        .frame(maxWidth: side ? nil : .infinity, maxHeight: side ? .infinity : nil)
        .background(Theme.panel.opacity(0.35))
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveringDivider = hovering
            setResizeCursor(hovering || dragging ? (side ? .resizeLeftRight : .resizeUpDown) : nil)
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    let start = dragStart ?? current
                    dragStart = start
                    dragging = true
                    let moved = start + (side ? value.translation.width : value.translation.height)
                    let fraction = share.first(of: available, custom: moved / available) / available
                    if side { customSide = fraction } else { customStacked = fraction }
                }
                .onEnded { _ in
                    dragStart = nil
                    dragging = false
                    if !hoveringDivider { setResizeCursor(nil) }
                }
        )
        .onTapGesture(count: 2) {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                if side { customSide = nil } else { customStacked = nil }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(lang.t("Divider between the editor and the results", "Divisória entre o editor e os resultados"))
        .accessibilityValue(Double(current / available).formatted(FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0)).locale(lang.locale)))
        .accessibilityAdjustableAction { direction in
            let step: CGFloat = direction == .increment ? 0.05 : -0.05
            let fraction = share.first(of: available, custom: current / available + step) / available
            if side { customSide = fraction } else { customStacked = fraction }
        }
    }

    private func setResizeCursor(_ cursor: NSCursor?) {
        if let cursor, !pushedCursor {
            cursor.push()
            pushedCursor = true
        } else if cursor == nil, pushedCursor {
            NSCursor.pop()
            pushedCursor = false
        }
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
/// curso, e os blocos `memoria`, `cola`, `pastas` e `alinhamento` viram desenhos.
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
            wide(CodeBlock(example: example, size: size))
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
        for run in out.runs where run.inlinePresentationIntent?.contains(.code) == true { out[run.range].backgroundColor = Theme.inlineCode }
        return out
    }
}
