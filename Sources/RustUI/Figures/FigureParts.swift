import CodeCore
import CodeUI
import LearnCore
import LearnUI
import SwiftUI

// The pieces the Rust figures share: the colors by role, a line of code, the named box, and the
// arrows from one point of the drawing to another.

/// The same colors as `Lifelines`: who owns, who only reads, and who writes alone.
enum RoleInk {
    static let owner = TokenPalette.type
    static let shared = TokenPalette.identifier
    static let exclusive = TokenPalette.keyword
    static let value = TokenPalette.number
}

/// The chosen example of a figure, in the space of the tallest of them all: switching examples
/// doesn't move the buttons below away from the pointer. Each example starts from the first step.
struct SameHeight<Option: Hashable, Content: View>: View {
    let option: Option
    let options: [Option]
    @ViewBuilder let content: (Option) -> Content

    init(_ option: Option, among options: [Option], @ViewBuilder content: @escaping (Option) -> Content) {
        self.option = option
        self.options = options
        self.content = content
    }

    var body: some View {
        TallestLayout {
            ForEach(options.filter { $0 != option }, id: \.self) { content($0).hidden().accessibilityHidden(true) }
            content(option).id(option)
        }
        .environment(\.figureFills, true)
    }
}

/// One piece on top of another, all with the height of the tallest. Reserving the space is not
/// enough: in a shorter figure the leftover would end up below the buttons, and they would move up.
private struct TallestLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)) }
        return CGSize(width: sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).max() ?? 0)
    }

    // Without this, SwiftUI lays everything out again to look for an alignment nobody uses.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            view.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: .init(width: proposal.width ?? bounds.width, height: bounds.height))
        }
    }
}

/// A short text in a code font that doesn't wrap.
struct Mono: View {
    @Environment(\.textScale) private var scale
    let text: String
    let size: CGFloat
    let color: Color
    let weight: Font.Weight

    init(_ text: String, size: CGFloat = 12, color: Color = Theme.text, weight: Font.Weight = .regular) {
        self.text = text
        self.size = size
        self.color = color
        self.weight = weight
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// A small label in a text font that doesn't wrap.
struct Caption: View {
    @Environment(\.textScale) private var scale
    let text: String
    let size: CGFloat
    let color: Color
    let weight: Font.Weight

    init(_ text: String, size: CGFloat = 11, color: Color = Theme.secondary, weight: Font.Weight = .regular) {
        self.text = text
        self.size = size
        self.color = color
        self.weight = weight
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight))
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// Colored code without line numbers.
struct CodeText: View {
    @Environment(\.codeLanguage) private var language
    @Environment(\.textScale) private var scale
    let code: String
    let size: CGFloat

    init(_ code: String, size: CGFloat = 12.5) {
        self.code = code
        self.size = size
    }

    var body: some View {
        Text(CodePalette.attributed(code, size: size * scale.figureScale, language: language)).fixedSize()
    }
}

/// A box with its name on top: a value in memory, a thread, a table.
struct NamedBox<Content: View>: View {
    @Environment(\.textScale) private var scale
    let name: String
    let detail: String?
    let tint: Color?
    let dashed: Bool
    let content: Content

    /// - detail: next to the name, in gray: the type or the size.
    /// - dashed: no longer exists, or not yet.
    init(_ name: String, detail: String? = nil, tint: Color? = nil, dashed: Bool = false, @ViewBuilder content: () -> Content) {
        self.name = name
        self.detail = detail
        self.tint = tint
        self.dashed = dashed
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 6 * scale.figureScale) {
            HStack(spacing: 8) {
                Mono(name, color: tint ?? Theme.text, weight: .semibold)
                if let detail { Mono(detail, size: 11, color: Theme.secondary) }
            }
            content
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background((tint ?? .clear).opacity(dashed ? 0.03 : 0.1), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint?.opacity(0.65) ?? Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }
}

/// A short value in a frame, like a field of a struct or a cell.
struct FieldChip: View {
    @Environment(\.textScale) private var scale
    let text: String
    let tint: Color?
    let lit: Bool
    let width: CGFloat?

    init(_ text: String, tint: Color? = nil, lit: Bool = false, width: CGFloat? = nil) {
        self.text = text
        self.tint = tint
        self.lit = lit
        self.width = width
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Mono(text, color: lit ? tint ?? Theme.text : Theme.text, weight: lit ? .semibold : .regular)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .frame(minWidth: width.map { $0 * scale.figureScale })
            .background((tint ?? .clear).opacity(lit ? 0.24 : 0.12), in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(lit ? 0.8 : 0.4)))
    }
}

// MARK: Arrows

private struct LinkEnds: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// An arrow from a piece marked with `linkEnd` to another.
struct FigureLink: Identifiable {
    /// Where it leaves and arrives: from the right of one to the left of the other, from the bottom
    /// to the top, or both ends on the same side, looping around the outside.
    enum Route { case across, back, down, up, aroundRight, aroundLeft }

    let id: String
    let from: String
    let to: String
    let tint: Color
    let dashed: Bool
    let route: Route

    init(_ from: String, to: String, tint: Color = Theme.link, dashed: Bool = false, route: Route = .across, id: String? = nil) {
        self.id = id ?? from
        self.from = from
        self.to = to
        self.tint = tint
        self.dashed = dashed
        self.route = route
    }
}

extension View {
    /// Marks the piece as the end of an arrow.
    func linkEnd(_ id: String) -> some View {
        // transform, not anchorPreference: a parent's would erase the children's.
        transformAnchorPreference(key: LinkEnds.self, value: .bounds) { $0[id] = $1 }
    }

    /// Draws the arrows over the pieces marked in here.
    func links(_ links: [FigureLink]) -> some View {
        overlayPreferenceValue(LinkEnds.self) { ends in
            GeometryReader { space in
                ForEach(links) { link in
                    if let from = ends[link.from], let to = ends[link.to] {
                        LinkArrow(from: space[from], to: space[to], route: link.route)
                            .stroke(link.tint, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round, dash: link.dashed ? [4, 4] : []))
                            .transition(.opacity)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct LinkArrow: Shape {
    var from: CGRect
    var to: CGRect
    let route: FigureLink.Route

    /// The same arrow moves to the new target.
    var animatableData: AnimatablePair<CGRect.AnimatableData, CGRect.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let start: CGPoint, end: CGPoint, first: CGPoint, second: CGPoint
        // The direction the arrow is moving when it arrives, to open the head.
        let heading: CGVector
        switch route {
        case .across:
            start = CGPoint(x: from.maxX + 1, y: from.midY); end = CGPoint(x: to.minX - 2, y: to.midY)
            let pull = max(16, (end.x - start.x) / 2)
            first = CGPoint(x: start.x + pull, y: start.y); second = CGPoint(x: end.x - pull, y: end.y)
            heading = CGVector(dx: 1, dy: 0)
        case .back:
            start = CGPoint(x: from.minX - 1, y: from.midY); end = CGPoint(x: to.maxX + 2, y: to.midY)
            let pull = max(16, (start.x - end.x) / 2)
            first = CGPoint(x: start.x - pull, y: start.y); second = CGPoint(x: end.x + pull, y: end.y)
            heading = CGVector(dx: -1, dy: 0)
        case .down:
            start = CGPoint(x: from.midX, y: from.maxY + 1); end = CGPoint(x: to.midX, y: to.minY - 2)
            let pull = max(8, (end.y - start.y) / 2)
            first = CGPoint(x: start.x, y: start.y + pull); second = CGPoint(x: end.x, y: end.y - pull)
            heading = CGVector(dx: 0, dy: 1)
        case .up:
            start = CGPoint(x: from.midX, y: from.minY - 1); end = CGPoint(x: to.midX, y: to.maxY + 2)
            let pull = max(8, (start.y - end.y) / 2)
            first = CGPoint(x: start.x, y: start.y - pull); second = CGPoint(x: end.x, y: end.y + pull)
            heading = CGVector(dx: 0, dy: -1)
        case .aroundRight, .aroundLeft:
            let right = route == .aroundRight
            start = CGPoint(x: right ? from.maxX + 1 : from.minX - 1, y: from.midY)
            end = CGPoint(x: right ? to.maxX + 2 : to.minX - 2, y: to.midY)
            let out = right ? max(start.x, end.x) + 34 : min(start.x, end.x) - 34
            first = CGPoint(x: out, y: start.y); second = CGPoint(x: out, y: end.y)
            heading = CGVector(dx: right ? -1 : 1, dy: 0)
        }
        return Path { path in
            path.move(to: start)
            path.addCurve(to: end, control1: first, control2: second)
            let back = CGPoint(x: end.x - heading.dx * 6, y: end.y - heading.dy * 6)
            let side = CGVector(dx: -heading.dy * 4, dy: heading.dx * 4)
            path.move(to: CGPoint(x: back.x + side.dx, y: back.y + side.dy))
            path.addLine(to: end)
            path.addLine(to: CGPoint(x: back.x - side.dx, y: back.y - side.dy))
        }
    }
}
