import LearnCore
import LearnUI
import SwiftUI

// As peças das figuras dos capítulos 12 a 17: páginas, tiras de índice, ligações e placares. Uma cor quer
// dizer a mesma coisa em todas elas.

enum AccessInk {
    static let index = TokenPalette.identifier
    static let table = TokenPalette.type
    /// O que está sendo lido agora.
    static let now = Theme.warn
    static let kept = Theme.pass
    static let wasted = Theme.fail
    /// Os caminhos que o planner compara.
    static let seqScan = TokenPalette.op
    static let indexScan = TokenPalette.identifier
    static let bitmapScan = TokenPalette.keyword
}

extension AppLanguage {
    /// Um número com o separador de milhar do idioma.
    func grouped(_ value: Int) -> String { value.formatted(.number.locale(locale)) }

    func fraction(_ value: Double, digits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }

    func percent(_ value: Double, digits: Int = 0) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(digits)).locale(locale))
    }
}

/// O comando que a figura está mostrando, colorido, num bloco que já nasce do tamanho do maior.
struct QueryText: View {
    @Environment(\.textScale) private var scale
    let code: String
    var reserving: [String] = []

    init(_ code: String, reserving: [String] = []) {
        self.code = code
        self.reserving = reserving
    }

    var body: some View {
        let full = 12.5 * min(scale, 1.4)
        ViewThatFits(in: .horizontal) {
            block(full).fixedSize()
            block(max(full * 0.86, Theme.minimumSize)).fixedSize()
            block(max(full * 0.86, Theme.minimumSize))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func block(_ size: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(reserving, id: \.self) { line($0, size).hidden().accessibilityHidden(true) }
            line(code, size).textSelection(.enabled)
        }
    }

    private func line(_ code: String, _ size: CGFloat) -> some View {
        Text(CodePalette.attributed(code, size: size)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
    }
}

/// Um número grande com o que ele conta embaixo.
struct ScoreTile: View {
    @Environment(\.textScale) private var scale
    let value: String
    let label: String
    var tint = Theme.text
    /// O número de que a figura está falando.
    var lit = true
    var minimum: CGFloat = 104

    init(_ value: String, _ label: String, tint: Color = Theme.text, lit: Bool = true, minimum: CGFloat = 104) {
        self.value = value
        self.label = label
        self.tint = tint
        self.lit = lit
        self.minimum = minimum
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(spacing: 1) {
            Text(value)
                .font(Theme.scaled(19, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(lit ? tint : Theme.secondary)
                .contentTransition(.numericText())
                .fixedSize()
            Text(label)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(minWidth: minimum * scale.figureScale, maxHeight: .infinity)
        .background(tint.opacity(lit ? 0.12 : 0), in: shape)
        .overlay(shape.strokeBorder(lit ? tint.opacity(0.5) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// Os placares lado a lado, da mesma altura.
struct ScoreRow<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { HStack(spacing: 10) { content }.fixedSize(horizontal: false, vertical: true) }
}

/// Um valor curto numa ficha: uma chave do índice, um ponteiro, uma linha.
struct KeyChip: View {
    enum Look { case plain, lit, dim, ghost }

    @Environment(\.textScale) private var scale
    let text: String
    var tint = AccessInk.index
    var look = Look.plain
    var size: CGFloat = 12

    init(_ text: String, tint: Color = AccessInk.index, look: Look = .plain, size: CGFloat = 12) {
        self.text = text
        self.tint = tint
        self.look = look
        self.size = size
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: look == .lit ? .bold : .medium, design: .monospaced))
            .foregroundStyle(look == .dim || look == .ghost ? Theme.secondary : Theme.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tint.opacity(look == .lit ? 0.34 : look == .plain ? 0.14 : 0.03), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 1 : look == .plain ? 0.45 : 0.25), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .ghost ? [3, 3] : [])))
    }
}

/// Uma quantidade de coisas iguais lado a lado (as folhas de um índice, as páginas de um arquivo), com as da vez acesas.
/// O que é estreito demais para se ver ganha a largura mínima.
struct Ribbon: View {
    struct Mark: Equatable { let range: Range<Int>, tint: Color }

    @Environment(\.textScale) private var scale
    let count: Int
    let tint: Color
    let marks: [Mark]
    var height: CGFloat = 13
    /// A largura de uma marca de uma coisa só.
    var least: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            let shape = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 3)
            context.fill(shape, with: .color(tint.opacity(0.13)))
            let unit = size.width / CGFloat(count)
            // As divisões só aparecem quando cabem.
            if unit > 4 {
                for i in 1..<count { context.fill(Path(CGRect(x: CGFloat(i) * unit, y: 0, width: 0.75, height: size.height)), with: .color(tint.opacity(0.35))) }
            }
            context.clip(to: shape)
            for mark in marks {
                let width = max(CGFloat(mark.range.count) * unit, least)
                let x = min(CGFloat(mark.range.lowerBound) * unit, size.width - width)
                context.fill(Path(CGRect(x: x, y: 0, width: width, height: size.height)), with: .color(mark.tint))
            }
            context.stroke(shape, with: .color(tint.opacity(0.5)), lineWidth: 1)
        }
        .frame(height: height * scale.figureScale)
    }
}

/// Uma página da tabela com uma célula por linha, e as linhas aproveitadas acesas.
struct RowSheet: View {
    @Environment(\.textScale) private var scale
    let title: String
    let rows: Int
    let lit: ClosedRange<Int>?
    /// Outras linhas acesas, soltas.
    var others: Set<Int> = []
    var tint = AccessInk.table
    var active = false
    var columns = 17
    var cell: CGFloat = 5.5

    var body: some View {
        let s = scale.figureScale, side = cell * s, lines = (rows + columns - 1) / columns
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        VStack(spacing: 4) {
            Text(title)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(active ? AccessInk.now : Theme.secondary)
                .fixedSize()
            Canvas { context, _ in
                for row in 0..<rows {
                    let on = (lit?.contains(row + 1) ?? false) || others.contains(row + 1)
                    let box = CGRect(x: CGFloat(row % columns) * side, y: CGFloat(row / columns) * side, width: side - 1, height: side - 1)
                    context.fill(Path(roundedRect: box, cornerRadius: 1), with: .color(on ? AccessInk.kept : tint.opacity(0.28)))
                }
            }
            .frame(width: CGFloat(columns) * side - 1, height: CGFloat(lines) * side - 1)
            .padding(5)
            .background(tint.opacity(0.07), in: shape)
            .overlay(shape.strokeBorder(active ? AccessInk.now : tint.opacity(0.5), lineWidth: active ? 1.75 : 1))
        }
    }
}

/// Lado a lado quando cabe, senão um em cima do outro.
struct Abreast<Content: View>: View {
    @Environment(\.textScale) private var scale
    /// A largura em que as colunas ainda se leem, no tamanho normal do texto.
    var minimum: CGFloat = 560
    var spacing: CGFloat = 16
    var alignment = VerticalAlignment.center
    @ViewBuilder let content: Content
    @State private var width: CGFloat = 0

    var body: some View {
        let across = width >= minimum * scale.figureScale
        let layout = across ? AnyLayout(HStackLayout(alignment: alignment, spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            layout { content }
        }
    }
}

/// Um seletor com o nome escrito do lado.
struct NamedPicker<Value: Hashable>: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]

    var body: some View {
        HStack(spacing: 7) {
            Text(label).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize().accessibilityHidden(true)
            FigurePicker(label: label, selection: $selection, options: options)
        }
    }
}

/// Os seletores de uma figura numa linha só, ou um embaixo do outro quando não cabem.
struct PickerRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { content }.fixedSize()
            VStack(spacing: 8) { content }
        }
    }
}

// MARK: Ligações entre partes do desenho

/// Um fio entre duas partes marcadas com `wireEnd`, da base de uma ao topo da outra.
struct Wire: Identifiable, Equatable {
    let from: String
    let to: String
    var tint = AccessInk.now
    var lit = true
    var id: String { "\(from)>\(to)" }
}

private struct WireEnds: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}

private struct WireShape: Shape {
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in _: CGRect) -> Path {
        Path { path in
            let middle = (from.y + to.y) / 2
            path.move(to: from)
            path.addCurve(to: to, control1: CGPoint(x: from.x, y: middle), control2: CGPoint(x: to.x, y: middle))
        }
    }
}

extension View {
    func wireEnd(_ id: String) -> some View { transformAnchorPreference(key: WireEnds.self, value: .bounds) { $0[id] = $1 } }

    /// Desenha os fios por trás das partes. - over: por cima delas.
    func wires(_ wires: [Wire], over: Bool = false) -> some View {
        modifier(Wiring(wires: wires, over: over))
    }
}

private struct Wiring: ViewModifier {
    let wires: [Wire]
    let over: Bool

    func body(content: Content) -> some View {
        if over {
            content.overlayPreferenceValue(WireEnds.self) { ends in drawing(ends) }
        } else {
            content.backgroundPreferenceValue(WireEnds.self) { ends in drawing(ends) }
        }
    }

    private func drawing(_ ends: [String: Anchor<CGRect>]) -> some View {
        GeometryReader { proxy in
            ForEach(wires) { wire in
                if let from = ends[wire.from].map({ proxy[$0] }), let to = ends[wire.to].map({ proxy[$0] }) {
                    WireShape(from: CGPoint(x: from.midX, y: from.maxY), to: CGPoint(x: to.midX, y: to.minY))
                        .stroke(wire.tint.opacity(wire.lit ? 1 : 0.4), style: StrokeStyle(lineWidth: wire.lit ? 2 : 1.2, lineCap: .round))
                        .transition(.opacity)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
