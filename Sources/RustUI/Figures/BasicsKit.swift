import LearnCore
import LearnUI
import SwiftUI

// O que as figuras dos primeiros capítulos dividem: as cores por papel, o quadro em que cada peça diz o
// seu lugar, a memória em linhas de 8 bytes, os controles e a resposta do rustc.

/// Uma cor por papel, a mesma em todas estas figuras.
enum RustInk {
    /// A etiqueta que diz qual variante um enum é.
    static let tag = TokenPalette.keyword
    static let data = TokenPalette.identifier
    static let second = TokenPalette.type
    static let text = TokenPalette.string
    static let number = TokenPalette.number
}

/// Um pedaço de código ou de memória numa figura.
struct CodeLabel: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var size: CGFloat
    var strong: Bool

    init(_ text: String, color: Color = Theme.text, size: CGFloat = 12.5, strong: Bool = false) {
        self.text = text
        self.color = color
        self.size = size
        self.strong = strong
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: strong ? .semibold : .regular, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// Um nome curto em fonte comum: o papel de uma peça, uma medida.
struct SmallLabel: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var strong: Bool

    init(_ text: String, color: Color = Theme.secondary, strong: Bool = false) {
        self.text = text
        self.color = color
        self.strong = strong
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: strong ? .semibold : .regular).monospacedDigit())
            .foregroundStyle(color)
            .fixedSize()
    }
}

// MARK: - Lugar e movimento

/// Desenha com a largura que a figura tem.
struct WithWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

private struct Pin: LayoutValueKey {
    struct Value: Equatable {
        var point = CGPoint.zero
        var anchor = UnitPoint.topLeading
    }

    static let defaultValue = Value()
}

/// Uma área de tamanho fixo em que cada peça diz o lugar dela com `pin`. Mudar o lugar anima a peça até lá.
struct PinBoard: Layout {
    let size: CGSize

    init(_ width: CGFloat, _ height: CGFloat) { size = CGSize(width: max(width, 0), height: max(height, 0)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let pin = view[Pin.self]
            view.place(at: CGPoint(x: bounds.minX + pin.point.x, y: bounds.minY + pin.point.y), anchor: pin.anchor, proposal: .unspecified)
        }
    }
}

extension View {
    /// - anchor: o ponto da peça que cai em `x`, `y`.
    func pin(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Pin.self, value: .init(point: CGPoint(x: x, y: y), anchor: anchor))
    }

    func pin(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).pin(rect.minX, rect.minY)
    }

    /// Anima a mudança, a menos que o aluno tenha pedido menos movimento.
    func moves(_ value: some Equatable, _ animation: Animation = .smooth(duration: 0.45)) -> some View {
        modifier(Moves(value: value, animation: animation))
    }

    /// A caixa de uma peça, tingida pelo papel dela.
    func inkBox(_ tint: Color, lit: Bool = true, dashed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return background(tint.opacity(lit ? 0.16 : 0.05), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.65 : 0.3), style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }
}

private struct Moves<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    let value: Value
    let animation: Animation

    func body(content: Content) -> some View { content.animation(still ? nil : animation, value: value) }
}

/// Uma seta reta ou em curva, que anda quando uma ponta muda de lugar e se desenha aos poucos com `trim`.
struct PointerArrow: Shape {
    var from: CGPoint
    var to: CGPoint
    /// Quanto a curva sai na horizontal antes de virar; zero é uma reta.
    var bend: CGFloat = 0
    var head: CGFloat = 6

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let before = bend == 0 ? from : CGPoint(x: to.x - (to.x >= from.x ? 1 : -1) * abs(bend), y: to.y)
        return Path { path in
            path.move(to: from)
            if bend == 0 {
                path.addLine(to: to)
            } else {
                path.addCurve(to: to, control1: CGPoint(x: from.x + (to.x >= from.x ? 1 : -1) * abs(bend), y: from.y), control2: before)
            }
            let angle = atan2(to.y - before.y, to.x - before.x)
            for side in [-0.5, 0.5] {
                path.move(to: to)
                path.addLine(to: CGPoint(x: to.x - head * cos(angle + side), y: to.y - head * sin(angle + side)))
            }
        }
    }
}

/// Riscos em diagonal: bytes que ninguém usa, ou o que ficou de fora.
struct Hatching: Shape {
    var gap: CGFloat = 5.5

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard rect.width > 0, rect.height > 0 else { return }
            for x in stride(from: rect.minX - rect.height, to: rect.maxX, by: gap) {
                let start = max(x, rect.minX), end = min(x + rect.height, rect.maxX)
                guard end > start else { continue }
                path.move(to: CGPoint(x: start, y: rect.maxY - (start - x)))
                path.addLine(to: CGPoint(x: end, y: rect.maxY - (end - x)))
            }
        }
    }
}

// MARK: - Controles e respostas

/// Um controle com o nome na frente e o valor atrás.
struct Knob: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var tint = Theme.text

    var body: some View {
        HStack(spacing: 10) {
            Text(label).foregroundStyle(Theme.secondary).fixedSize()
            Slider(value: Binding(get: { Double(value) }, set: { value = min(max(Int($0.rounded()), range.lowerBound), range.upperBound) }),
                   in: Double(range.lowerBound)...Double(range.upperBound))
                .frame(minWidth: 90, maxWidth: 220)
                .accessibilityLabel(label)
                .accessibilityValue(Text(verbatim: "\(value)"))
            ZStack(alignment: .leading) {
                Text(verbatim: "\(range.upperBound)").hidden()
                Text(verbatim: "\(value)").foregroundStyle(tint)
            }
            .fontWeight(.semibold)
            .monospacedDigit()
            .fixedSize()
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .figureControls()
    }
}

/// Um controle de liga e desliga, com o rótulo em Markdown.
struct FigureSwitch: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var isOn: Bool

    init(_ label: String, isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(MarkdownText.attributed(label, size: 12 * scale.figureScale)).foregroundStyle(Theme.text).fixedSize()
        }
        .toggleStyle(.namedSwitch)
        .figureControls(from: .mini)
    }
}

/// O que uma cor quer dizer, em palavras.
struct ColorKey: View {
    @Environment(\.textScale) private var scale
    let name: String
    let tint: Color?

    init(_ name: String, _ tint: Color?) {
        self.name = name
        self.tint = tint
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        HStack(spacing: 5) {
            Group {
                if let tint {
                    shape.fill(tint.opacity(0.3)).overlay(shape.strokeBorder(tint))
                } else {
                    Hatching(gap: 4).stroke(Theme.tertiary.opacity(0.7), lineWidth: 1).overlay(shape.strokeBorder(Theme.tertiary.opacity(0.7)))
                }
            }
            .frame(width: 12 * scale.figureScale, height: 12 * scale.figureScale)
            FigureNote(name)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// O que o rustc responde: compila, avisa ou recusa, com a primeira linha da mensagem de verdade. A caixa
/// já nasce com a altura da maior resposta.
struct RustcSays: View {
    enum Outcome: Hashable {
        case compiles(String)
        case warns(String)
        case fails(String)
        /// Compila e para rodando.
        case panics(String)
    }

    @Environment(\.textScale) private var scale
    let outcome: Outcome
    let reserving: [Outcome]

    init(_ outcome: Outcome, reserving: [Outcome] = []) {
        self.outcome = outcome
        self.reserving = reserving
    }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(reserving, id: \.self) { box($0).hidden().accessibilityHidden(true) }
            box(outcome)
        }
        .frame(maxWidth: 560)
    }

    private func box(_ outcome: Outcome) -> some View {
        let (symbol, tint, text, mono): (String, Color, String, Bool) = switch outcome {
        case .compiles(let text): ("checkmark.circle.fill", Theme.pass, text, false)
        case .warns(let text): ("exclamationmark.triangle.fill", Theme.warn, text, true)
        case .fails(let text): ("xmark.octagon.fill", Theme.fail, text, true)
        case .panics(let text): ("bolt.trianglebadge.exclamationmark.fill", Theme.fail, text, true)
        }
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            if mono {
                Text(verbatim: text)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                FigureNote(text, color: Theme.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .inkBox(tint)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A memória em palavras

/// Um trecho de bytes: um campo, uma etiqueta, ou o que sobra.
struct ByteBlock: Identifiable, Equatable {
    let id: String
    let offset: Int
    let count: Int
    let name: String
    /// Sem cor, é espaço que ninguém usa.
    let tint: Color?
    /// O que cada byte guarda, quando a figura mostra.
    let bytes: [String]

    init(_ name: String, at offset: Int, count: Int, tint: Color?, bytes: [String] = [], id: String? = nil) {
        self.id = id ?? name
        self.offset = offset
        self.count = count
        self.name = name
        self.tint = tint
        self.bytes = bytes
    }
}

/// A memória de um valor em linhas de 8 bytes, com a posição de cada byte. Um bloco que muda de lugar anda
/// até o novo. Cada bloco cabe numa linha ou ocupa linhas inteiras.
struct WordGrid: View {
    @Environment(\.textScale) private var scale
    let size: Int
    let blocks: [ByteBlock]
    /// As linhas que o desenho reserva, para nada descer quando o valor muda de tamanho.
    let rows: Int
    /// A altura de uma linha.
    let height: CGFloat

    init(size: Int, blocks: [ByteBlock], rows: Int? = nil, height: CGFloat = 46) {
        self.height = height
        self.size = size
        self.blocks = blocks
        self.rows = rows ?? (size + 7) / 8
    }

    var body: some View {
        WithWidth { width in
            let gutter = 24 * scale.figureScale, top = 18 * scale.figureScale
            let cell = min((width - gutter) / 8, 46 * scale.figureScale)
            let row = height * scale.figureScale
            PinBoard(gutter + cell * 8, top + row * CGFloat(rows)) {
                ForEach(0..<8, id: \.self) { column in
                    SmallLabel("\(column)", color: Theme.tertiary).pin(gutter + (CGFloat(column) + 0.5) * cell, top - 3, .bottom)
                }
                ForEach(0..<(size + 7) / 8, id: \.self) { index in
                    SmallLabel("\(index * 8)", color: Theme.tertiary).pin(gutter - 6, top + (CGFloat(index) + 0.5) * row, .trailing)
                }
                ForEach(blocks) { block in
                    let lines = CGFloat(max((block.offset % 8 + block.count + 7) / 8, 1))
                    let wide = CGFloat(min(block.count, 8))
                    face(block, cell: cell)
                        .pin(CGRect(x: gutter + CGFloat(block.offset % 8) * cell + 1, y: top + CGFloat(block.offset / 8) * row + 1,
                                    width: wide * cell - 2, height: lines * row - 2))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(blocks.map { "\($0.name), \($0.offset)–\($0.offset + $0.count - 1)" }.joined(separator: "; "))
    }

    private func face(_ block: ByteBlock, cell: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return ZStack {
            if let tint = block.tint {
                shape.fill(tint.opacity(0.2)).overlay(shape.strokeBorder(tint.opacity(0.7)))
            } else {
                Hatching().stroke(Theme.tertiary.opacity(0.4), lineWidth: 1).overlay(shape.strokeBorder(Theme.tertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            }
            VStack(spacing: 2) {
                if !block.bytes.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(Array(block.bytes.enumerated()), id: \.offset) { _, byte in
                            CodeLabel(byte, size: 12, strong: true).frame(maxWidth: .infinity)
                        }
                    }
                }
                ViewThatFits(in: .horizontal) {
                    SmallLabel(block.name, color: block.tint ?? Theme.secondary, strong: true)
                    SmallLabel(String(block.name.prefix(1)), color: block.tint ?? Theme.secondary, strong: true)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}
