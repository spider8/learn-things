import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The LR automaton of the expression grammar, with the twelve states at hand-picked positions.
/// When wide, each state shows its kernel; when narrow, only its number.
struct ExpressionAutomaton: View {
    static let table = LRTable(.expression, method: .slr)

    @Environment(\.demoRoom) private var room
    @Environment(\.textScale) private var scale
    let automaton: LRAutomaton
    /// The edges discovered so far; the states appear with them.
    var edges: Set<LRAutomaton.Edge>
    /// The states on the stack, bottom to top: the path between them stays highlighted.
    var path: [Int] = []
    /// The part of the path that the reduce is about to undo.
    var undone: [Int] = []
    var active: Int?
    var activeColor = Theme.link
    var numbersOnly = false
    var select: ((Int) -> Void)?

    init(
        _ automaton: LRAutomaton, edges: some Sequence<LRAutomaton.Edge>, path: [Int] = [], undone: [Int] = [], active: Int? = nil,
        activeColor: Color = Theme.link, numbersOnly: Bool = false, select: ((Int) -> Void)? = nil
    ) {
        self.automaton = automaton
        self.edges = Set(edges)
        self.path = path
        self.undone = undone
        self.active = active
        self.activeColor = activeColor
        self.numbersOnly = numbersOnly
        self.select = select
    }

    private struct Spot { let column: CGFloat, row: CGFloat }

    private static let wide: [Spot] = [
        (0, 2), (1, 0), (1, 3), (1, 1), (1, 2), (2, 1), (2, 0), (3, 3), (3, 1), (4, 1), (4, 3), (3, 2),
    ].map { Spot(column: $0.0, row: $0.1) }
    private static let tall: [Spot] = [
        (0, 0), (2, 0), (0, 1), (1, 0.5), (1, 1.5), (1, 2.5), (2, 1), (0, 2), (2, 2), (1, 3.5), (0, 3), (2, 3),
    ].map { Spot(column: $0.0, row: $0.1) }

    /// Where the label of crossing edges sits, so one doesn't land on top of another.
    private static let wideLabels: [String: CGFloat] = ["0num": 0.3, "4F": 0.72, "4num": 0.66, "6(": 0.24, "7num": 0.3, "4E": 0.6]
    /// With the discs the edges get longer, and the crossings move.
    private static let discLabels = wideLabels.merging(["4F": 0.4, "4E": 0.76]) { $1 }
    private static let tallLabels: [String: CGFloat] = ["0num": 0.36, "4T": 0.72, "6num": 0.7, "4E": 0.76, "6(": 0.4, "0(": 0.55, "6T": 0.4]

    var body: some View {
        let cards = !numbersOnly && room >= 640
        let spread = cards ? CGSize(width: 148, height: 102) : room >= 640 ? CGSize(width: 128, height: 76) : CGSize(width: 122, height: 86)
        let node = cards ? CGSize(width: 116, height: 48) : CGSize(width: 38, height: 38)
        let spots = cards || room >= 640 ? Self.wide : Self.tall
        let labels = cards ? Self.wideLabels : room >= 640 ? Self.discLabels : Self.tallLabels
        // On the left, room for the entry arrow.
        let margin = CGSize(width: node.width / 2 + 28, height: node.height / 2 + 12)
        let natural = CGSize(
            width: spots.map(\.column).max()! * spread.width + margin.width + node.width / 2 + 8,
            height: spots.map(\.row).max()! * spread.height + margin.height * 2
        )
        let shown = Set(edges.map(\.to)).union([0])
        let steps = Set(zip(path, path.dropFirst()).map { [$0, $1] }), back = Set(zip(undone, undone.dropFirst()).map { [$0, $1] })
        FitDiagram(natural: natural, readable: 0.95, upTo: scale * 1.2) { zoom in
            AutomatonGraph(
                nodes: spots.indices.map { s in
                    GraphNode(
                        id: s,
                        center: CGPoint(x: margin.width + spots[s].column * spread.width, y: margin.height + spots[s].row * spread.height),
                        size: node, round: !cards, hidden: !shown.contains(s)
                    )
                },
                edges: automaton.edges.map { edge in
                    GraphEdge(
                        from: edge.from, to: edge.to, label: edge.symbol, bend: 7, loop: .degrees(cards ? 0 : 20),
                        labelAt: labels["\(edge.from)\(edge.symbol)"] ?? 0.5,
                        color: KindColor.of(automaton.grammar.kind(edge.symbol)),
                        look: !edges.contains(edge) ? .hidden : back.contains([edge.from, edge.to]) ? .undone : steps.contains([edge.from, edge.to]) ? .lit : path.isEmpty ? .plain : .faded
                    )
                },
                zoom: zoom, active: active, activeColor: activeColor
            ) { node in
                state(node.id, cards: cards, lit: path.contains(node.id), zoom: zoom)
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func state(_ s: Int, cards: Bool, lit: Bool, zoom: CGFloat) -> some View {
        let drawn = Group {
            if cards {
                StateCard(automaton: automaton, state: s, lit: lit, zoom: zoom)
            } else {
                StateDisc(name: "\(s)", lit: lit, zoom: zoom)
            }
        }
        if let select {
            Button { select(s) } label: { drawn.contentShape(Rectangle()) }.buttonStyle(.plain)
        } else {
            drawn
        }
    }
}

/// A miniature LR state: the number and the kernel items.
private struct StateCard: View {
    let automaton: LRAutomaton
    let state: Int
    let lit: Bool
    let zoom: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8 * zoom, style: .continuous)
        HStack(spacing: 6 * zoom) {
            Text("\(state)")
                .font(.system(size: 13 * zoom, weight: .bold, design: .monospaced))
                .foregroundStyle(lit ? Theme.link : Theme.secondary)
                .frame(width: 18 * zoom)
            VStack(alignment: .leading, spacing: 1 * zoom) {
                ForEach(automaton.states[state].kernel, id: \.self) { ItemText(automaton: automaton, item: $0, size: 11 * zoom) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 6 * zoom)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(lit ? Theme.node.mix(with: Theme.link, by: 0.2) : Theme.node, in: shape)
        .overlay(shape.strokeBorder(lit ? Theme.link : Theme.edge, lineWidth: (lit ? 2 : 1.2) * zoom))
        .accessibilityElement(children: .combine)
    }
}

/// An item: the production with the dot, which is the only highlighted part.
struct ItemText: View {
    let automaton: LRAutomaton
    let item: LRAutomaton.Item
    var size: CGFloat = 13
    var color = Theme.text

    var body: some View {
        let rule = automaton.grammar.rules[item.rule]
        let before = rule.rhs.prefix(item.dot).map { $0 + " " }.joined()
        let after = rule.rhs.dropFirst(item.dot).map { " " + $0 }.joined()
        Text("\(Text("\(rule.lhs) → \(before)").foregroundStyle(color))\(Text("•").foregroundStyle(Theme.link).bold())\(Text(after).foregroundStyle(color))")
            .font(.system(size: size, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(automaton.text(of: item))
    }
}
