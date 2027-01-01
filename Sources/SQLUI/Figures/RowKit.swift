import LearnCore
import LearnUI
import SQLCore
import SwiftUI

// The pieces of the figures of chapters 1 to 11: table rows that move, values, bars, live SQL and
// the pickers. A color means the same thing in all of them.

enum RowInk {
    /// The left or outer table, and the right or inner one.
    static let left = TokenPalette.identifier
    static let right = TokenPalette.type
    /// The key: the value that matches two rows or determines others.
    static let key = TokenPalette.number
    /// What the command computes: the frame, the group, the state.
    static let work = TokenPalette.keyword
    static let null = TokenPalette.op
    static let kept = Theme.pass
    static let dropped = Theme.fail
}

/// The SQL the figure is showing, colored. It shrinks a little before wrapping.
struct LiveSQL: View {
    @Environment(\.textScale) private var scale
    let code: String
    /// The other texts that may appear: the block is born at the size of the largest.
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

/// A menu picker with its name on top, for a figure with several.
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
            .figureControls()
            .fixedSize()
        }
    }
}

/// A figure's toggle, with text at the guide's scale.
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
            .figureControls()
    }
}

/// The state in which a row, cell or value appears.
enum RowLook { case idle, lit, faded, gone }

/// A value in a box: a row's cell, a list's element.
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

extension AppLanguage {
    /// Cents as store money: `1.836,21` or `1,836.21`. Rounds before dividing, like the server's `round`.
    func cents(_ value: Double) -> String { decimal(value.rounded() / 100, digits: 2) }

    func decimal(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).rounded(rule: .toNearestOrAwayFromZero).locale(locale))
    }
}

/// A query in lines, with the current clause highlighted.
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

/// A label with the name of a row, an attribute or an item.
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

/// A box with a title and chips inside, born at the height of its largest content.
struct ChipBox<Chips: View, Most: View>: View {
    let title: String
    let detail: String
    var tint = RowInk.work
    @ViewBuilder let chips: Chips
    /// The chips of the fullest moment, hidden: they hold the place.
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

/// Boxes linked by arrows: a small graph or a tree, with nodes at positions from 0 to 1.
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

/// The arrow from one box to another, edge to edge.
struct NodeLink: Shape {
    let from: CGRect
    let to: CGRect
    /// To the side, when there's an arrow in each direction.
    var shift: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var a = CGPoint(x: from.midX, y: from.midY), b = CGPoint(x: to.midX, y: to.midY)
        let length = max(hypot(b.x - a.x, b.y - a.y), 1), u = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
        a.x -= u.y * shift; a.y += u.x * shift; b.x -= u.y * shift; b.y += u.x * shift
        // How far the arrow travels inside the box: from the shifted point to the first edge in its
        // direction.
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

/// Side by side when it fits the requested width, otherwise one on top of the other.
struct SideBySide<Content: View>: View {
    @Environment(\.textScale) private var scale
    /// The width at which the columns are still readable, at normal text size.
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
    /// The columns of a `SideBySide` are one below the other.
    @Entry var isStacked = false
}

/// The arrow between two columns of a `SideBySide`: it points down when they stack.
struct FlowArrow: View {
    @Environment(\.isStacked) private var stacked
    var body: some View { FigureArrow(symbol: stacked ? "arrow.down" : "arrow.right") }
}

/// Bars with name and value, on the same scale. A bar that hasn't appeared yet holds its place.
struct FigureBars: View {
    struct Bar: Identifiable {
        let id: String
        let name: String
        let value: String
        /// The share of the width, from 0 to 1.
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

/// A line that moves with its ends.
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

/// A logical value in its color, with the word.
struct TruthBox: View {
    let value: Truth
    var look = RowLook.idle
    var size: CGFloat = 13

    var body: some View {
        ValueBox(text: value.rawValue, tint: value.tint, look: look, width: size * 4.4, height: size * 1.9, size: size)
    }
}

/// A gate that lets the row through or not: the `WHERE`, the `CHECK`, a filter.
struct GateTile: View {
    @Environment(\.textScale) private var scale
    let title: String
    let rule: String
    let verdict: String
    /// Nil: not known yet.
    let passes: Bool?

    var body: some View {
        FigureTile(tint: passes.map { $0 ? RowInk.kept : RowInk.dropped }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    FigureTitle(title, mono: true)
                    FigureNote(rule)
                }
                Label { FigureNote(verdict, color: Theme.text) } icon: {
                    Image(systemName: passes.map { $0 ? "checkmark.circle.fill" : "xmark.circle.fill" } ?? "circle.dotted").accessibilityRemoveTraits(.isSelected)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(passes.map { $0 ? RowInk.kept : RowInk.dropped } ?? Theme.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
