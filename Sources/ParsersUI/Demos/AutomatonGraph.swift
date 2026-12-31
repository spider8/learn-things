import LearnCore
import LearnUI
import SwiftUI

// An automaton's drawing: states linked by curved edges with the tip on the state's border and the
// symbol in a gap in the line. The lexer, the LR items and the stack use the same one.

/// Where an edge goes: the curve between the two states, cut at their borders and opened around the label.
struct EdgeCurve: Equatable {
    let points: [CGPoint]
    private(set) var label: CGPoint
    /// The tip's point and direction.
    let tip: CGPoint
    let angle: Double

    /// - bend: how far the middle of the curve moves away from the straight line, to the left of
    ///   someone walking along it (on screen, upward
    ///   when it goes to the right).
    init(from: CGRect, to: CGRect, bend: CGFloat, round: Bool, labelAt: CGFloat) {
        let a = CGPoint(x: from.midX, y: from.midY), b = CGPoint(x: to.midX, y: to.midY)
        let length = max(hypot(b.x - a.x, b.y - a.y), 1)
        let normal = CGPoint(x: (b.y - a.y) / length, y: -(b.x - a.x) / length)
        let control = CGPoint(x: (a.x + b.x) / 2 + normal.x * bend * 2, y: (a.y + b.y) / 2 + normal.y * bend * 2)
        self.init(from: from, to: to, round: round, labelAt: labelAt) { t in
            let u = 1 - t
            return CGPoint(
                x: u * u * a.x + 2 * u * t * control.x + t * t * b.x,
                y: u * u * a.y + 2 * u * t * control.y + t * t * b.y
            )
        }
    }

    /// A loop that leaves the state in the `loop` direction and returns to it. The label sits on the outside.
    init(around rect: CGRect, loop: Angle, reach: CGFloat, round: Bool, text: CGSize) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        func out(_ turn: Double) -> CGPoint {
            let distance = hypot(rect.width, rect.height) / 2 + reach
            return CGPoint(x: center.x + CGFloat(cos(loop.radians + turn)) * distance * 1.25, y: center.y + CGFloat(sin(loop.radians + turn)) * distance * 1.25)
        }
        let c1 = out(-0.55), c2 = out(0.55)
        self.init(from: rect, to: rect, round: round, labelAt: 0.5) { t in
            let u = 1 - t
            return CGPoint(
                x: u * u * u * center.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * center.x,
                y: u * u * u * center.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * center.y
            )
        }
        let across = CGFloat(cos(loop.radians)), down = CGFloat(sin(loop.radians))
        label.x += across * (text.width / 2 + 3)
        label.y += down * (text.height / 2 + 3)
    }

    private init(from: CGRect, to: CGRect, round: Bool, labelAt: CGFloat, at curve: (CGFloat) -> CGPoint) {
        let samples = (0...90).map { curve(CGFloat($0) / 90) }
        let start = samples.firstIndex { !Self.contains(from.insetBy(dx: -1, dy: -1), $0, round) } ?? 0
        let end = samples.lastIndex { !Self.contains(to.insetBy(dx: -3, dy: -3), $0, round) } ?? samples.count - 1
        let visible = Array(samples[min(start, end)...max(start, end)])
        points = visible
        label = visible[min(Int(CGFloat(visible.count - 1) * labelAt), visible.count - 1)]
        tip = visible.last!
        let before = visible[max(visible.count - 5, 0)]
        angle = Double(atan2(tip.y - before.y, tip.x - before.x))
    }

    private static func contains(_ rect: CGRect, _ point: CGPoint, _ round: Bool) -> Bool {
        guard round else { return rect.contains(point) }
        let dx = (point.x - rect.midX) / (rect.width / 2), dy = (point.y - rect.midY) / (rect.height / 2)
        return dx * dx + dy * dy <= 1
    }

    /// The line, with the label gap, up to just before the tip.
    func path(gap: CGSize) -> Path {
        let hole = CGRect(x: label.x - gap.width / 2, y: label.y - gap.height / 2, width: gap.width, height: gap.height)
        var path = Path(), drawing = false
        for point in points.dropLast(2) {
            if gap.width > 0, hole.contains(point) { drawing = false; continue }
            if drawing { path.addLine(to: point) } else { path.move(to: point); drawing = true }
        }
        return path
    }

    func head(size: CGFloat) -> Path {
        Path { path in
            path.move(to: tip)
            for side in [-0.42, 0.42] {
                path.addLine(to: CGPoint(x: tip.x - size * CGFloat(cos(angle + side)), y: tip.y - size * CGFloat(sin(angle + side))))
            }
            path.closeSubpath()
        }
    }
}

struct GraphNode: Identifiable {
    let id: Int
    let center: CGPoint
    let size: CGSize
    var round = true
    var hidden = false

    var frame: CGRect { CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height) }
}

struct GraphEdge: Identifiable {
    enum Look { case plain, lit, faded, hidden, undone }

    let from: Int
    let to: Int
    let label: String
    var bend: CGFloat = 0
    /// Which way a state's loop onto itself points.
    var loop: Angle = .degrees(-90)
    var labelAt: CGFloat = 0.5
    var color: Color = Theme.text
    var look = Look.plain

    /// What identifies the edge when the label changes while it's visible.
    var key: String?

    var textSize: CGSize { CGSize(width: CGFloat(label.count) * 7.4 + 7, height: 16) }

    var id: String { key ?? "\(from) \(label) \(to)" }
}

/// An automaton drawn at natural size `size`, times `zoom`.
struct AutomatonGraph<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let nodes: [GraphNode]
    let edges: [GraphEdge]
    var zoom: CGFloat = 1
    /// The state the machine is in: a halo that moves from one to another, hugging the outline. A
    /// detached ring would look like a final state's double outline.
    var active: Int?
    var activeColor = Theme.link
    /// The initial state gets the entry arrow.
    var entry: Int? = 0
    @ViewBuilder let content: (GraphNode) -> Content

    var body: some View {
        let frames = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        ZStack(alignment: .topLeading) {
            if let entry, let node = frames[entry], !node.hidden { entryArrow(node) }
            ForEach(edges) { edge in
                if let from = frames[edge.from], let to = frames[edge.to] { EdgeView(edge: edge, curve: curve(edge, from, to), zoom: zoom) }
            }
            ForEach(nodes) { node in
                content(node)
                    .frame(width: node.size.width * zoom, height: node.size.height * zoom)
                    .scaleEffect(node.hidden && !still ? 0.6 : 1)
                    .opacity(node.hidden ? 0 : 1)
                    .accessibilityHidden(node.hidden)
                    .position(x: node.center.x * zoom, y: node.center.y * zoom)
            }
            if let active, let node = frames[active] {
                let shape = RoundedRectangle(cornerRadius: node.round ? node.size.width : 11 * zoom, style: node.round ? .circular : .continuous)
                shape.stroke(activeColor.opacity(0.42), lineWidth: 7 * zoom)
                    .frame(width: (node.size.width + 7) * zoom, height: (node.size.height + 7) * zoom)
                    .position(x: node.center.x * zoom, y: node.center.y * zoom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func curve(_ edge: GraphEdge, _ from: GraphNode, _ to: GraphNode) -> EdgeCurve {
        edge.from == edge.to
            ? EdgeCurve(around: from.frame, loop: edge.loop, reach: from.round ? 18 : 36, round: from.round, text: edge.textSize)
            : EdgeCurve(from: from.frame, to: to.frame, bend: edge.bend, round: from.round, labelAt: edge.labelAt)
    }

    private func entryArrow(_ node: GraphNode) -> some View {
        let end = node.frame.minX - 4
        return Path { path in
            path.move(to: CGPoint(x: end - 18, y: node.center.y))
            path.addLine(to: CGPoint(x: end - 4, y: node.center.y))
            path.move(to: CGPoint(x: end, y: node.center.y))
            path.addLine(to: CGPoint(x: end - 7, y: node.center.y - 4))
            path.addLine(to: CGPoint(x: end - 7, y: node.center.y + 4))
            path.closeSubpath()
        }
        .applying(CGAffineTransform(scaleX: zoom, y: zoom))
        .stroke(Theme.figureLine, style: StrokeStyle(lineWidth: 1.6 * zoom, lineJoin: .round))
        .accessibilityHidden(true)
    }

    /// An edge. When it appears, the line grows from the source to the destination.
    private struct EdgeView: View {
        let edge: GraphEdge
        let curve: EdgeCurve
        let zoom: CGFloat

        var body: some View {
            let shown = edge.look != .hidden
            let width: CGFloat = edge.look == .lit || edge.look == .undone ? 2.6 : 1.4
            let line: Color = switch edge.look {
            case .lit: Theme.link
            case .undone: TokenPalette.op
            default: Theme.edge
            }
            let gap = edge.from == edge.to ? .zero : edge.textSize
            let grow = CGAffineTransform(scaleX: zoom, y: zoom)
            ZStack(alignment: .topLeading) {
                curve.path(gap: gap).applying(grow)
                    .trim(from: 0, to: shown ? 1 : 0)
                    .stroke(line, style: StrokeStyle(lineWidth: width * zoom, lineCap: .round, dash: edge.look == .undone ? [1, 6 * zoom] : []))
                curve.head(size: width > 2 ? 11 : 8.5).applying(grow)
                    .fill(line)
                    .opacity(shown ? 1 : 0)
                Text(edge.label)
                    .font(.system(size: 12 * zoom, weight: width > 2 ? .bold : .semibold, design: .monospaced))
                    .foregroundStyle(edge.color)
                    .fixedSize()
                    .opacity(shown ? 1 : 0)
                    .position(x: curve.label.x * zoom, y: curve.label.y * zoom)
            }
            .opacity(edge.look == .faded ? 0.6 : 1)
            .accessibilityHidden(true)
        }
    }
}

/// A round state; a final one has a double outline and the name of the rule it recognizes.
struct StateDisc: View {
    let name: String
    var rule: String?
    var final = false
    var lit = false
    var tint = Theme.link
    var zoom: CGFloat = 1

    var body: some View {
        ZStack {
            Circle().fill(lit ? tint.opacity(0.26) : Theme.node)
            Circle().strokeBorder(lit ? tint : Theme.edge, lineWidth: (lit ? 2.2 : 1.4) * zoom)
            if final {
                Circle().inset(by: 3.6 * zoom).strokeBorder(lit ? tint : Theme.edge, lineWidth: 1.1 * zoom)
            }
            VStack(spacing: 0) {
                Text(name)
                    .font(.system(size: 13 * zoom, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                if let rule {
                    Text(rule)
                        .font(.system(size: 10.5 * zoom, weight: .bold, design: .monospaced))
                        .foregroundStyle(lit ? tint : Theme.secondary)
                }
            }
            .lineLimit(1)
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}
