import LearnCore
import LearnUI
import SQLCore
import SwiftUI

// As peças das figuras dos capítulos 1 a 11: linhas de tabela que andam, valores, barras, o SQL vivo
// e os seletores. Uma cor quer dizer a mesma coisa em todas elas.

enum RowInk {
    /// A tabela da esquerda ou de fora, e a da direita ou de dentro.
    static let left = TokenPalette.identifier
    static let right = TokenPalette.type
    /// A chave: o valor que casa duas linhas ou determina outros.
    static let key = TokenPalette.number
    /// O que o comando calcula: a moldura, o grupo, o estado.
    static let work = TokenPalette.keyword
    static let null = TokenPalette.op
    static let kept = Theme.pass
    static let dropped = Theme.fail
}

/// O SQL que a figura está mostrando, colorido. Encolhe um pouco antes de quebrar a linha.
struct LiveSQL: View {
    @Environment(\.textScale) private var scale
    let code: String
    /// Os outros textos que podem aparecer: o bloco já nasce do tamanho do maior.
    var reserving: [String] = []

    init(_ code: String, reserving: [String] = []) {
        self.code = code
        self.reserving = reserving
    }

    var body: some View {
        let full = 12.5 * min(scale, 1.4)
        ViewThatFits(in: .horizontal) {
            block(full).fixedSize()
            block(max(full * 0.88, Theme.minimumSize)).fixedSize()
            block(max(full * 0.88, Theme.minimumSize))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func block(_ size: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(reserving, id: \.self) { text($0, size).hidden().accessibilityHidden(true) }
            text(code, size).textSelection(.enabled)
        }
    }

    private func text(_ code: String, _ size: CGFloat) -> some View {
        Text(CodePalette.attributed(code, size: size)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
    }
}

/// Um seletor em menu com o nome em cima, para uma figura com vários.
struct FigureMenu<Value: Hashable>: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]

    init(_ label: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.label = label
        _selection = selection
        self.options = options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(Theme.secondary)
            Picker(label, selection: $selection) {
                ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .fixedSize()
        }
    }
}

/// Uma chave da figura, com o texto na escala do guia.
struct FigureCheck: View {
    let title: String
    @Binding var isOn: Bool

    init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) { FigureNote(title, color: Theme.text) }
            .toggleStyle(.checkbox)
            .controlSize(.small)
    }
}

/// O estado em que uma linha, célula ou valor aparece.
enum RowLook { case idle, lit, faded, gone }

/// Um valor numa caixa: a célula de uma linha, um elemento de uma lista.
struct ValueBox: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint: Color?
    var look = RowLook.idle
    var width: CGFloat?
    var height: CGFloat = 30
    var size: CGFloat = 14

    var body: some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let null = text == "NULL"
        let ink = tint ?? (null ? RowInk.null : Theme.tertiary)
        Text(text)
            .font(Theme.scaled(null ? size * 0.82 : size, scale: scale, maxFactor: 1.4, weight: look == .lit ? .bold : .medium, design: .monospaced))
            .strikethrough(look == .gone)
            .foregroundStyle(look == .lit ? ink : null ? RowInk.null : Theme.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, width == nil ? 7 : 0)
            .frame(width: width.map { $0 * s }, height: height * s)
            .frame(minWidth: height * s)
            .background(ink.opacity(look == .lit ? 0.22 : look == .idle ? 0.1 : 0.04), in: shape)
            .overlay(shape.strokeBorder(ink.opacity(look == .lit ? 0.85 : look == .idle ? 0.4 : 0.3), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .gone ? [3, 3] : [])))
            .opacity(look == .faded ? 0.45 : look == .gone ? 0.7 : 1)
    }
}

/// Um número com o nome embaixo; `lit` destaca o que a figura está comparando.
struct FigureCount: View {
    @Environment(\.textScale) private var scale
    let value: String
    let label: String
    var tint = Theme.text
    var lit = true
    var minimum: CGFloat = 96

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Theme.scaled(19, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(lit ? tint : Theme.secondary)
                .contentTransition(.numericText())
                .fixedSize()
            FigureNote(label, color: lit ? Theme.text : Theme.secondary, lines: .center)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minWidth: minimum * scale.figureScale)
        .background(tint.opacity(lit ? 0.13 : 0), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(lit ? tint.opacity(0.55) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }
}

extension AppLanguage {
    /// Centavos como dinheiro da loja: `1.836,21` ou `1,836.21`. Arredonda antes de dividir, como o `round` do servidor.
    func cents(_ value: Double) -> String { decimal(value.rounded() / 100, digits: 2) }

    func decimal(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).rounded(rule: .toNearestOrAwayFromZero).locale(locale))
    }

    /// A quantidade com o nome no número certo.
    func many(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        let number = n.formatted(.number.locale(locale))
        return t("\(number) \(n == 1 ? en : enMany)", "\(number) \(n == 1 ? pt : ptMany)")
    }
}

/// Uma consulta em linhas, com a cláusula da vez acesa.
struct QueryLines: View {
    @Environment(\.textScale) private var scale
    let lines: [(part: Int?, text: String)]
    let lit: Set<Int>
    var tint = RowInk.work

    init(_ lines: [(part: Int?, text: String)], lit: Set<Int>, tint: Color = RowInk.work) {
        self.lines = lines
        self.lit = lit
        self.tint = tint
    }

    var body: some View {
        let full = 12 * min(scale, 1.4)
        ViewThatFits(in: .horizontal) {
            block(full).fixedSize()
            block(max(full * 0.88, Theme.minimumSize)).fixedSize()
            block(max(full * 0.88, Theme.minimumSize))
        }
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map(\.text).joined(separator: "\n"))
        .accessibilityValue(lines.filter { $0.part.map(lit.contains) ?? false }.map(\.text).joined(separator: "\n"))
    }

    private func block(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                let on = lines[i].part.map(lit.contains) ?? false
                Text(CodePalette.attributed(lines[i].text, size: size))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 1.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { Rectangle().fill(on ? tint.opacity(0.18) : .clear) }
                    .overlay(alignment: .leading) { Rectangle().fill(on ? tint : .clear).frame(width: 3) }
                    .opacity(lit.isEmpty || on || lines[i].part == nil ? 1 : 0.6)
            }
        }
    }
}

/// Uma etiqueta com o nome de uma linha, um atributo ou um item.
struct RowChip: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint = RowInk.left
    var look = RowLook.idle

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: look == .lit ? .bold : .medium, design: .monospaced))
            .strikethrough(look == .gone)
            .foregroundStyle(look == .lit ? tint : look == .idle ? Theme.text : Theme.secondary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(look == .lit ? 0.24 : look == .idle ? 0.11 : 0.03), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 0.85 : look == .idle ? 0.4 : 0.35), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .gone ? [3, 3] : [])))
            .opacity(look == .faded ? 0.5 : 1)
    }
}

/// Uma caixa com título e fichas dentro, que já nasce com a altura do seu maior conteúdo.
struct ChipBox<Chips: View, Most: View>: View {
    let title: String
    let detail: String
    var tint = RowInk.work
    @ViewBuilder let chips: Chips
    /// As fichas do momento mais cheio, escondidas: guardam o lugar.
    @ViewBuilder let most: Most

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureTitle(title, color: tint)
            FigureNote(detail)
            ZStack(alignment: .topLeading) {
                FlowLayout(spacing: 5) { most }.hidden().accessibilityHidden(true)
                FlowLayout(spacing: 5) { chips }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(0.07), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(tint.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }
}

/// Caixas ligadas por setas: um grafo pequeno ou uma árvore, com os nós em posições de 0 a 1.
struct NodeGraph: View {
    struct Node { let name: String, x: CGFloat, y: CGFloat }

    @Environment(\.textScale) private var scale
    let nodes: [Node]
    let edges: [(from: String, to: String)]
    let look: (String) -> RowLook
    /// As setas percorridas agora.
    let hot: (String, String) -> Bool
    var tint = RowInk.work
    var height: CGFloat = 180

    var body: some View {
        GeometryReader { box in
            let boxes = Dictionary(uniqueKeysWithValues: nodes.map { ($0.name, frame($0, in: box.size)) })
            ZStack(alignment: .topLeading) {
                ForEach(edges.indices, id: \.self) { i in
                    let edge = edges[i]
                    let twoWay = edges.contains { $0.from == edge.to && $0.to == edge.from }
                    let on = hot(edge.from, edge.to)
                    NodeLink(from: boxes[edge.from] ?? .zero, to: boxes[edge.to] ?? .zero, shift: twoWay ? 7 : 0)
                        .stroke(on ? tint : Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: on ? 2 : 1.2, lineCap: .round, lineJoin: .round))
                }
                ForEach(nodes, id: \.name) { node in
                    let place = boxes[node.name] ?? .zero
                    RowChip(text: node.name, tint: tint, look: look(node.name)).position(x: place.midX, y: place.midY)
                }
            }
        }
        .frame(height: height * scale.figureScale)
    }

    private func frame(_ node: Node, in size: CGSize) -> CGRect {
        let s = scale.figureScale
        let width = (CGFloat(node.name.count) * 7.4 + 16) * s, height = 24 * s
        return CGRect(x: node.x * (size.width - width), y: node.y * (size.height - height), width: width, height: height)
    }
}

/// A seta de uma caixa a outra, da borda à borda.
struct NodeLink: Shape {
    let from: CGRect
    let to: CGRect
    /// Para o lado, quando há uma seta em cada sentido.
    var shift: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var a = CGPoint(x: from.midX, y: from.midY), b = CGPoint(x: to.midX, y: to.midY)
        let length = max(hypot(b.x - a.x, b.y - a.y), 1), u = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
        a.x -= u.y * shift; a.y += u.x * shift; b.x -= u.y * shift; b.y += u.x * shift
        // Quanto a seta anda dentro da caixa: do ponto deslocado até a primeira borda no sentido dela.
        func inside(_ box: CGRect, _ sign: CGFloat) -> CGFloat {
            func reach(_ half: CGFloat, _ offset: CGFloat, _ way: CGFloat) -> CGFloat { way == 0 ? .infinity : ((way > 0 ? half : -half) - offset) / way }
            return min(reach(box.width / 2, -u.y * shift, u.x * sign), reach(box.height / 2, u.x * shift, u.y * sign)) + 3
        }
        let start = inside(from, 1), end = length - inside(to, -1)
        let p = CGPoint(x: a.x + u.x * start, y: a.y + u.y * start), q = CGPoint(x: a.x + u.x * end, y: a.y + u.y * end)
        return Path { path in
            path.move(to: p)
            path.addLine(to: q)
            path.move(to: CGPoint(x: q.x - 6 * u.x - 4 * u.y, y: q.y - 6 * u.y + 4 * u.x))
            path.addLine(to: q)
            path.addLine(to: CGPoint(x: q.x - 6 * u.x + 4 * u.y, y: q.y - 6 * u.y - 4 * u.x))
        }
    }
}

/// Lado a lado quando cabe na largura pedida, senão um em cima do outro.
struct SideBySide<Content: View>: View {
    @Environment(\.textScale) private var scale
    /// A largura em que as colunas ainda se leem, no tamanho normal do texto.
    var minimum: CGFloat = 560
    var spacing: CGFloat = 14
    var alignment = VerticalAlignment.top
    @ViewBuilder let content: Content
    @State private var width: CGFloat = 0

    var body: some View {
        let across = width >= minimum * scale.figureScale
        let layout = across ? AnyLayout(HStackLayout(alignment: alignment, spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            layout { content }.environment(\.isStacked, !across)
        }
    }
}

extension EnvironmentValues {
    /// As colunas de um `SideBySide` estão uma embaixo da outra.
    @Entry var isStacked = false
}

/// A seta entre duas colunas de um `SideBySide`: aponta para baixo quando elas se empilham.
struct FlowArrow: View {
    @Environment(\.isStacked) private var stacked
    var body: some View { FigureArrow(symbol: stacked ? "arrow.down" : "arrow.right") }
}

/// Barras com nome e valor, na mesma escala. Uma barra que ainda não apareceu guarda o lugar.
struct FigureBars: View {
    struct Bar: Identifiable {
        let id: String
        let name: String
        let value: String
        /// A parte da largura, de 0 a 1.
        let part: Double
        var tint = RowInk.work
        var shown = true
    }

    @Environment(\.textScale) private var scale
    let bars: [Bar]

    var body: some View {
        let s = scale.figureScale
        Grid(alignment: .leading, horizontalSpacing: 9, verticalSpacing: 6) {
            ForEach(bars) { bar in
                GridRow {
                    FigureNote(bar.name, color: bar.shown ? Theme.text : Theme.secondary).fixedSize()
                    GeometryReader { box in
                        Capsule().fill(bar.tint.opacity(0.85))
                            .frame(width: bar.shown ? max(box.size.width * bar.part, 3) : 0)
                    }
                    .frame(minWidth: 60 * s)
                    .frame(height: 9 * s)
                    Text(bar.value)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(bar.tint)
                        .contentTransition(.numericText())
                        .fixedSize()
                        .gridColumnAlignment(.trailing)
                        .opacity(bar.shown ? 1 : 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityHidden(!bar.shown)
            }
        }
        .frame(maxWidth: 520 * s)
    }
}

/// Um traço que anda com as pontas.
struct Segment: Shape {
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            path.addLine(to: to)
        }
    }
}

extension Truth {
    var tint: Color {
        switch self {
        case .yes: RowInk.kept
        case .no: RowInk.dropped
        case .unknown: RowInk.null
        }
    }
}

/// Um valor lógico na sua cor, com a palavra.
struct TruthBox: View {
    let value: Truth
    var look = RowLook.idle
    var size: CGFloat = 13

    var body: some View {
        ValueBox(text: value.rawValue, tint: value.tint, look: look, width: size * 4.4, height: size * 1.9, size: size)
    }
}

/// Uma porta que deixa a linha passar ou não: o `WHERE`, o `CHECK`, um filtro.
struct GateTile: View {
    @Environment(\.textScale) private var scale
    let title: String
    let rule: String
    let verdict: String
    /// Nulo: ainda não se sabe.
    let passes: Bool?

    var body: some View {
        FigureTile(tint: passes.map { $0 ? RowInk.kept : RowInk.dropped }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    FigureTitle(title, mono: true)
                    FigureNote(rule)
                }
                Label { FigureNote(verdict, color: Theme.text) } icon: {
                    Image(systemName: passes.map { $0 ? "checkmark.circle.fill" : "xmark.circle.fill" } ?? "circle.dotted")
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(passes.map { $0 ? RowInk.kept : RowInk.dropped } ?? Theme.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
