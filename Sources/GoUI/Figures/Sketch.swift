import LearnCore
import LearnUI
import SwiftUI

/// A cor de cada papel, a mesma em todas as figuras do curso.
enum GoInk {
    /// Um número, um elemento, o que uma variável guarda.
    static let value = TokenPalette.type
    static let text = TokenPalette.string
    static let type = TokenPalette.keyword
    static let function = TokenPalette.identifier
    static let pointer = Theme.link
    /// O que ficou para depois: os `defer`.
    static let later = TokenPalette.keyword
    /// O que acabou de mudar, ou o que o passo olha.
    static let now = Theme.warn
    /// Uma runa, pela quantidade de bytes que ocupa.
    static func rune(_ size: Int) -> Color { [value, type, text, function][min(max(size, 1), 4) - 1] }
    /// Lugar vazio, sobra, o que ninguém usa.
    static let spare = Theme.tertiary
}

/// Um desenho em medidas próprias: caixas, células, fios e textos com lugar marcado. O `id` atravessa os
/// passos de uma figura, e o que muda de lugar é a mesma forma andando.
struct Sketch {
    enum Look {
        case plain
        /// É dele que o passo fala.
        case lit
        case dim
        /// Um lugar vazio.
        case hollow
        /// Ninguém mais aponta para ele: à espera do coletor.
        case lost
        case wrong
        case right
    }

    struct Box: Identifiable {
        let id: String
        var rect: CGRect
        var tint = GoInk.spare
        var look = Look.plain
        var title = ""
        /// O nome é código, e não uma palavra.
        var mono = true
        var titleTint: Color?
    }

    struct Cell: Identifiable {
        let id: String
        var text: String
        var rect: CGRect
        var tint = GoInk.value
        var look = Look.plain
        var size: CGFloat = 13
        var mono = true
        /// Quanto ele espera para andar, quando vários andam um depois do outro.
        var delay = 0.0
        var alignment = Alignment.center
    }

    struct Wire: Identifiable {
        /// Reto; saindo e chegando de lado; de cima para baixo; descendo reto e virando no fim; indo reto de lado
        /// e virando no fim; ou dando a volta pela direita, para sair e chegar do mesmo lado.
        enum Bend { case straight, across, down, drop, corner, around }
        let id: String
        var from: CGPoint
        var to: CGPoint
        var tint = GoInk.pointer
        var look = Look.plain
        var bend = Bend.straight
        var tip = true
        /// Uma bolinha onde o fio nasce, para um ponteiro que sai de dentro de uma célula.
        var tail = false
    }

    struct Label: Identifiable {
        let id: String
        var text: String
        var at: CGPoint
        var anchor = UnitPoint.topLeading
        var tint = Theme.secondary
        var size: CGFloat = 11
        var strong = false
        var mono = false
    }

    var boxes: [Box] = []
    var cells: [Cell] = []
    var wires: [Wire] = []
    var labels: [Label] = []
}

/// O desenho no tamanho pedido. Um texto não encolhe abaixo de 10 pt.
struct SketchView: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let sketch: Sketch
    /// O tamanho do desenho, o mesmo em todos os passos: a figura não pula de altura.
    let size: CGSize
    var zoom: CGFloat = 1
    let spoken: String

    var body: some View {
        PinBoard(size: CGSize(width: size.width * zoom, height: size.height * zoom)) {
            ForEach(sketch.boxes) { box($0) }
            ForEach(sketch.wires) { wire($0) }
            ForEach(sketch.cells) { cell($0) }
            ForEach(sketch.labels) { label in
                Text(verbatim: label.text)
                    .font(.system(size: max(label.size * zoom, Theme.minimumSize), weight: label.strong ? .semibold : .regular, design: label.mono ? .monospaced : .default).monospacedDigit())
                    .foregroundStyle(label.tint)
                    .fixedSize()
                    .pinned(CGPoint(x: label.at.x * zoom, y: label.at.y * zoom), label.anchor)
                    .transition(.opacity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func box(_ box: Sketch.Box) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = tint(box.tint, box.look)
        return ZStack(alignment: .topLeading) {
            shape.fill(tint.opacity([.lit, .right, .wrong].contains(box.look) ? 0.16 : box.look == .plain ? 0.07 : 0.02))
            shape.strokeBorder(tint.opacity(box.look == .plain ? 0.6 : box.look == .dim ? 0.3 : 0.9), style: stroke(box.look))
            if !box.title.isEmpty {
                Text(verbatim: box.title)
                    .font(.system(size: max(11.5 * zoom, Theme.minimumSize), weight: .semibold, design: box.mono ? .monospaced : .default))
                    .foregroundStyle(box.look == .dim || box.look == .lost ? Theme.tertiary : box.titleTint ?? Theme.secondary)
                    .fixedSize()
                    .padding(.leading, 8 * zoom)
                    .padding(.top, 5 * zoom)
            }
        }
        .frame(width: box.rect.width * zoom, height: box.rect.height * zoom, alignment: .topLeading)
        .pinned(CGPoint(x: box.rect.minX * zoom, y: box.rect.minY * zoom), .topLeading)
        .transition(.opacity)
    }

    private func cell(_ cell: Sketch.Cell) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = tint(cell.tint, cell.look)
        let fill = switch cell.look {
        case .plain: 0.18
        case .lit, .wrong, .right: 0.36
        case .dim, .lost: 0.05
        case .hollow: 0.0
        }
        return Text(verbatim: cell.text)
            .font(.system(size: max(cell.size * zoom, Theme.minimumSize), weight: cell.look == .lit ? .bold : .medium, design: cell.mono ? .monospaced : .default).monospacedDigit())
            .foregroundStyle(cell.look == .dim || cell.look == .lost || cell.look == .hollow ? Theme.tertiary : Theme.text)
            .fixedSize()
            .padding(.horizontal, cell.alignment == .center ? 0 : 8 * zoom)
            .frame(width: cell.rect.width * zoom, height: cell.rect.height * zoom, alignment: cell.alignment)
            .background(tint.opacity(fill), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(cell.look == .plain ? 0.55 : cell.look == .dim ? 0.3 : 0.9), style: stroke(cell.look)))
            .pinned(CGPoint(x: cell.rect.minX * zoom, y: cell.rect.minY * zoom), .topLeading)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            .animation(still ? nil : .smooth(duration: 0.45).delay(cell.delay), value: cell.rect)
    }

    private func wire(_ wire: Sketch.Wire) -> some View {
        let strong = wire.look == .lit
        return WirePath(from: wire.from, to: wire.to, zoom: zoom, bend: wire.bend, tip: wire.tip, tail: wire.tail)
            .stroke(tint(wire.tint, wire.look).opacity(wire.look == .dim ? 0.35 : 1),
                    style: StrokeStyle(lineWidth: (strong ? 2.25 : 1.5) * max(zoom, 0.9), lineCap: .round, lineJoin: .round, dash: wire.look == .hollow || wire.look == .lost ? [4, 4] : []))
            .frame(width: size.width * zoom, height: size.height * zoom)
            .pinned(.zero, .topLeading)
            .transition(.opacity)
    }

    private func tint(_ own: Color, _ look: Sketch.Look) -> Color {
        switch look {
        case .lit: GoInk.now
        case .wrong: Theme.fail
        case .right: Theme.pass
        case .hollow, .lost: GoInk.spare
        case .plain, .dim: own
        }
    }

    private func stroke(_ look: Sketch.Look) -> StrokeStyle {
        switch look {
        case .lit, .wrong, .right: StrokeStyle(lineWidth: 1.75)
        case .hollow, .lost: StrokeStyle(lineWidth: 1, dash: [4, 3])
        case .plain, .dim: StrokeStyle(lineWidth: 1)
        }
    }
}

/// O desenho do tamanho da coluna, até `growth` vezes o original.
struct FittedSketch: View {
    @Environment(\.textScale) private var scale
    let sketch: Sketch
    let size: CGSize
    var growth: CGFloat = 1.3
    let spoken: String

    var body: some View {
        MeasuredWidth { width in
            SketchView(sketch: sketch, size: size, zoom: min(width / size.width, growth * scale.figureScale), spoken: spoken)
        }
    }
}

/// Desenha sabendo a largura que a figura tem.
struct MeasuredWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

// MARK: - O quadro

private struct Pin: LayoutValueKey {
    struct Value: Equatable {
        var point = CGPoint.zero
        var anchor = UnitPoint.topLeading
    }

    static let defaultValue = Value()
}

extension View {
    /// O ponto `anchor` da peça cai em `point` do quadro.
    func pinned(_ point: CGPoint, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Pin.self, value: .init(point: point, anchor: anchor))
    }
}

/// Uma área de tamanho fixo em que cada peça diz o lugar dela.
struct PinBoard: Layout {
    let size: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let pin = view[Pin.self]
            view.place(at: CGPoint(x: bounds.minX + pin.point.x, y: bounds.minY + pin.point.y), anchor: pin.anchor, proposal: .unspecified)
        }
    }
}

/// Um fio com a ponta de seta; as pontas andam junto com o que elas ligam.
private struct WirePath: Shape {
    var from: CGPoint
    var to: CGPoint
    let zoom: CGFloat
    let bend: Sketch.Wire.Bend
    let tip: Bool
    let tail: Bool

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let a = CGPoint(x: from.x * zoom, y: from.y * zoom), b = CGPoint(x: to.x * zoom, y: to.y * zoom)
        return Path { path in
            if tail { path.addEllipse(in: CGRect(x: a.x - 1.5 * zoom, y: a.y - 1.5 * zoom, width: 3 * zoom, height: 3 * zoom)) }
            path.move(to: a)
            // O ponto de onde a curva chega diz para onde a ponta aponta.
            var before = a
            switch bend {
            case .straight: path.addLine(to: b)
            case .across:
                let reach = max(abs(b.x - a.x) / 2, 14 * zoom) * (b.x >= a.x ? 1 : -1)
                before = CGPoint(x: b.x - reach, y: b.y)
                path.addCurve(to: b, control1: CGPoint(x: a.x + reach, y: a.y), control2: before)
            case .down:
                let reach = max(abs(b.y - a.y) / 2, 10 * zoom) * (b.y >= a.y ? 1 : -1)
                before = CGPoint(x: b.x, y: b.y - reach)
                path.addCurve(to: b, control1: CGPoint(x: a.x, y: a.y + reach), control2: before)
            case .around:
                let reach = max(a.x, b.x) + 30 * zoom
                before = CGPoint(x: reach, y: b.y)
                path.addCurve(to: b, control1: CGPoint(x: reach, y: a.y), control2: before)
            case .drop:
                let turn = min(abs(b.x - a.x), abs(b.y - a.y))
                before = CGPoint(x: a.x, y: b.y)
                path.addLine(to: CGPoint(x: a.x, y: b.y - turn * (b.y >= a.y ? 1 : -1)))
                path.addQuadCurve(to: b, control: before)
            case .corner:
                let turn = min(abs(b.x - a.x), abs(b.y - a.y), 14 * zoom)
                let up: CGFloat = b.y >= a.y ? 1 : -1, right: CGFloat = b.x >= a.x ? 1 : -1
                before = CGPoint(x: b.x, y: a.y + turn * up)
                path.addLine(to: CGPoint(x: b.x - turn * right, y: a.y))
                path.addQuadCurve(to: before, control: CGPoint(x: b.x, y: a.y))
                path.addLine(to: b)
            }
            let length = hypot(b.x - before.x, b.y - before.y)
            guard tip, length > 0.5 else { return }
            let u = CGVector(dx: (b.x - before.x) / length, dy: (b.y - before.y) / length), head = 6.5 * zoom
            for side in [-0.65, 0.65] {
                path.move(to: CGPoint(x: b.x - u.dx * head - u.dy * head * side, y: b.y - u.dy * head + u.dx * head * side))
                path.addLine(to: b)
            }
        }
    }
}

extension View {
    /// Anima a troca de um valor da figura, ou não, com Reduzir Movimento ligado.
    func glides(_ value: some Equatable, over seconds: Double = 0.45) -> some View { modifier(Glide(value: value, seconds: seconds)) }
}

private struct Glide<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    let value: Value
    let seconds: Double

    func body(content: Content) -> some View { content.animation(still ? nil : .smooth(duration: seconds), value: value) }
}

/// Riscos na diagonal: bytes que ninguém usa.
struct Stripes: Shape {
    var gap: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        Path { path in
            var x = rect.minX - rect.height
            while x < rect.maxX {
                let start = max(x, rect.minX), end = min(x + rect.height, rect.maxX)
                if end > start {
                    path.move(to: CGPoint(x: start, y: rect.maxY - (start - x)))
                    path.addLine(to: CGPoint(x: end, y: rect.maxY - (end - x)))
                }
                x += gap
            }
        }
    }
}
