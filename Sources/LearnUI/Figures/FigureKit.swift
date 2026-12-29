import LearnCore
import SwiftUI

// As peças de desenho das figuras, as mesmas em todos os cursos. Procure aqui antes de
// desenhar: célula, tecla, nota, cartão, seletor, passo numerado e etiqueta de valor.

extension EnvironmentValues {
    /// A cor do curso, para o destaque principal de uma figura.
    @Entry package var figureAccent: Color = TokenPalette.identifier
    /// A cor da linha da vez no código de uma figura, para o curso cuja cor se confunde com a do erro.
    @Entry package var figureLine: Color?
}

extension EnvironmentValues {
    /// A nota escrita embaixo do desenho, em Markdown.
    @Entry package var figureNote: String?
}

extension View {
    /// O que o leitor de tela diz de um desenho, que para ele é uma peça só. O texto vem em Markdown, como as
    /// notas. Se é a própria nota da figura, o desenho fica calado: ela já é lida logo abaixo.
    package func figureDescription(_ markdown: String) -> some View { modifier(FigureDescription(markdown: markdown)) }
}

private struct FigureDescription: ViewModifier {
    @Environment(\.figureNote) private var note
    let markdown: String

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(MarkdownText.plain(markdown))
            .accessibilityHidden(markdown == note)
    }
}

/// O tamanho de um controle com o texto normal. O sistema só tem degraus, e cada um sobe com o texto do guia.
package enum ControlStep {
    case mini, small, regular

    package func size(_ scale: CGFloat) -> ControlSize {
        let steps: [ControlSize] = switch self {
        case .mini: [.mini, .small, .regular]
        case .small: [.small, .regular, .large]
        // O cabeçalho de um laboratório já é normal, e fica do tamanho das figuras quando elas o alcançam.
        case .regular: [.regular, .regular, .large]
        }
        return steps[scale < 1.2 ? 0 : scale < 1.45 ? 1 : 2]
    }
}

extension View {
    /// Os controles de uma figura ou de um laboratório, no tamanho que acompanha o texto em volta. Num `Picker`
    /// segmentado, `rebuilt` refaz o controle na troca de degrau: sem isso o AppKit muda a altura e deixa a letra
    /// do tamanho anterior.
    package func figureControls(from step: ControlStep = .small, rebuilt: Bool = false) -> some View {
        modifier(FigureControls(step: step, rebuilt: rebuilt))
    }
}

private struct FigureControls: ViewModifier {
    @Environment(\.textScale) private var scale
    let step: ControlStep
    let rebuilt: Bool

    func body(content: Content) -> some View {
        let size = step.size(scale)
        if rebuilt {
            // Dentro de uma pilha, e não solto: num `ViewThatFits`, duas opções no mesmo degrau teriam o mesmo
            // `id`, e o SwiftUI derruba o app com "child view IDs must be unique".
            ZStack { content.controlSize(size).id(size) }
        } else {
            content.controlSize(size)
        }
    }
}

extension CGFloat {
    /// Até onde as células e as fontes de uma figura acompanham o tamanho do texto.
    package var figureScale: CGFloat { Swift.min(self, 1.4) }
}

/// Um caractere como ele aparece numa figura: a quebra e o espaço ficam visíveis.
package func visibleGlyph(_ char: Character) -> String {
    switch char {
    case "\n": "↵"
    case " ": "·"
    default: String(char)
    }
}

package func visibleText(_ text: String) -> String { String(text.map { visibleGlyph($0) }.joined()) }

/// Uma célula de memória com um caractere, ou vazia e tracejada.
package struct GlyphCell: View {
    @Environment(\.textScale) private var scale
    let char: Character?
    var tint: Color?
    var strong = false
    var side: CGFloat = 32

    package init(char: Character?, tint: Color? = nil, strong: Bool = false, side: CGFloat = 32) {
        self.char = char
        self.tint = tint
        self.strong = strong
        self.side = side
    }

    package var body: some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let faint = char == "\n" || char == " "
        Text(char.map(visibleGlyph) ?? " ")
            .font(Theme.scaled(side * 0.47, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(strong ? tint ?? Theme.text : faint ? Theme.secondary : Theme.text)
            .frame(width: side * s, height: side * 1.1 * s)
            .background((tint ?? .clear).opacity(strong ? 0.24 : 0.13), in: shape)
            .background(Theme.fill, in: shape)
            .overlay {
                if char == nil {
                    shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else {
                    shape.strokeBorder(strong ? (tint ?? Theme.tertiary).opacity(0.8) : Theme.hairline)
                }
            }
    }
}

/// Um texto em células pequenas, lado a lado.
package struct GlyphStrip: View {
    let text: String
    var tint: (Int) -> Color? = { _ in nil }
    var side: CGFloat = 22

    package init(text: String, tint: @escaping (Int) -> Color? = { _ in nil }, side: CGFloat = 22) {
        self.text = text
        self.tint = tint
        self.side = side
    }

    package var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, char in
                let color = tint(i)
                GlyphCell(char: char, tint: color, strong: color != nil, side: side)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visibleText(text))
    }
}

/// Uma tecla do teclado.
package struct Keycap: View {
    @Environment(\.textScale) private var scale
    let key: String
    var tint: Color?
    var size: CGFloat = 13

    package init(key: String, tint: Color? = nil, size: CGFloat = 13) {
        self.key = key
        self.tint = tint
        self.size = size
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(key)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint ?? Theme.text)
            .fixedSize()
            .padding(.horizontal, size * 0.5)
            .padding(.vertical, size * 0.26)
            .frame(minWidth: size * 1.95 * scale.figureScale)
            .background((tint ?? .clear).opacity(0.14), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.45)))
            .padding(.bottom, 2)
            .background((tint ?? Theme.tertiary).opacity(0.45), in: shape)
    }
}

package struct FigureArrow: View {
    @Environment(\.textScale) private var scale
    var symbol = "arrow.right"

    package init(symbol: String = "arrow.right") {
        self.symbol = symbol
    }

    package var body: some View {
        Image(systemName: symbol)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(Theme.tertiary)
            .accessibilityHidden(true)
    }
}

/// Texto de apoio dentro de uma figura.
package struct FigureNote: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.secondary
    /// Os outros textos que podem aparecer no mesmo lugar: a nota já nasce com a altura do maior, e um
    /// botão embaixo dela não foge do ponteiro entre um clique e outro.
    var reserving: [String] = []
    var lines = TextAlignment.leading

    package init(_ text: String, color: Color = Theme.secondary, reserving: [String] = [], lines: TextAlignment = .leading) {
        self.lines = lines
        self.text = text
        self.color = color
        self.reserving = reserving
    }

    package var body: some View {
        ZStack(alignment: lines == .center ? .top : .topLeading) {
            ForEach(reserving, id: \.self) { line($0).hidden() }
            line(text)
        }
    }

    private func line(_ text: String) -> some View {
        Text(MarkdownText.attributed(text, size: max(12.5 * min(scale, 1.6), Theme.minimumSize)))
            .foregroundStyle(color)
            .multilineTextAlignment(lines)
            .fixedSize(horizontal: false, vertical: true)
    }
}

package struct FigureTitle: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.text
    var mono = false

    package init(_ text: String, color: Color = Theme.text, mono: Bool = false) {
        self.text = text
        self.color = color
        self.mono = mono
    }

    package var body: some View {
        Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.6, weight: .semibold, design: mono ? .monospaced : .default))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Uma caixa dentro do cartão da figura.
package struct FigureTile<Content: View>: View {
    var tint: Color?
    private let content: Content

    package init(tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        content
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background((tint ?? .clear).opacity(0.1), in: shape)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(tint?.opacity(0.5) ?? Theme.hairline))
    }
}

/// Caixas de mesma largura em colunas que cabem na largura, e de mesma altura em cada linha. As que
/// sobram na última linha ficam no centro dela.
package struct TileGrid<Content: View>: View {
    @Environment(\.textScale) private var scale
    var minimum: CGFloat = 210
    private let content: Content

    package init(minimum: CGFloat = 210, @ViewBuilder content: () -> Content) {
        self.minimum = minimum
        self.content = content()
    }

    package var body: some View {
        TileLayout(minimum: minimum * scale.figureScale, spacing: 10) { content }
    }
}

private struct TileLayout: Layout {
    let minimum: CGFloat
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? CGFloat(subviews.count) * (minimum + spacing) - spacing
        let rows = rows(subviews, width: width)
        return CGSize(width: width, height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            let count = CGFloat(row.items.count)
            var x = bounds.midX - (row.tile * count + spacing * (count - 1)) / 2
            for index in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(width: row.tile, height: row.height))
                x += row.tile + spacing
            }
            y += row.height + spacing
        }
    }

    private func rows(_ subviews: Subviews, width: CGFloat) -> [(items: Range<Int>, tile: CGFloat, height: CGFloat)] {
        guard !subviews.isEmpty, width.isFinite else { return [] }
        let columns = min(max(Int((width + spacing) / (minimum + spacing)), 1), subviews.count)
        let tile = max((width - spacing * CGFloat(columns - 1)) / CGFloat(columns), 0)
        return stride(from: 0, to: subviews.count, by: columns).map { start in
            let items = start..<min(start + columns, subviews.count)
            return (items, tile, items.map { subviews[$0].sizeThatFits(.init(width: tile, height: nil)).height }.max() ?? 0)
        }
    }
}

/// A escolha de um momento ou exemplo da figura: segmentada, ou num menu quando não cabe.
package struct FigurePicker<Value: Hashable>: View {
    @Environment(\.figureChoice) private var photographed
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]

    package init(label: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.label = label
        self._selection = selection
        self.options = options
    }

    package var body: some View {
        ViewThatFits(in: .horizontal) {
            picker.pickerStyle(.segmented).fixedSize()
            picker.pickerStyle(.menu).fixedSize()
        }
        .figureControls(rebuilt: true)
        .onAppear {
            if let photographed, options.indices.contains(photographed) { selection = options[photographed].0 }
        }
    }

    private var picker: some View {
        Picker(label, selection: $selection) {
            ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
        }
        .labelsHidden()
    }
}

/// O número de um passo, na cor do curso.
package struct StageNumber: View {
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let number: Int

    package init(number: Int) {
        self.number = number
    }

    package var body: some View {
        Text("\(number)")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
            .foregroundStyle(accent)
            .frame(width: 24 * scale.figureScale, height: 24 * scale.figureScale)
            .background(accent.opacity(0.16), in: .circle)
    }
}

/// A linha que liga o número de um passo ao do seguinte.
package struct StageLine: View {
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent

    package init() {}

    package var body: some View {
        let side = 24 * scale.figureScale
        Rectangle().fill(accent.opacity(0.35)).frame(width: 2)
            .padding(.top, side + 3)
            .padding(.bottom, 3)
            .padding(.leading, side / 2 - 1)
    }
}

/// Um campo e o valor dele.
package struct ValueChip: View {
    @Environment(\.textScale) private var scale
    let name: String
    let value: String
    var tint = TokenPalette.identifier

    package init(name: String, value: String, tint: Color = TokenPalette.identifier) {
        self.name = name
        self.value = value
        self.tint = tint
    }

    package var body: some View {
        HStack(spacing: 6) {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value).foregroundStyle(tint).fontWeight(.semibold)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
