import SwiftUI

/// A node of a tree with children below: a query plan, the DOM.
package struct OutlineNode: Identifiable {
    package let id: Int
    let depth: Int
    let title: String
    let note: String?
    let tint: Color?

    /// - id: unique in the tree; usually the node's order.
    package init(_ id: Int, depth: Int, _ title: String, note: String? = nil, tint: Color? = nil) {
        self.id = id
        self.depth = depth
        self.title = title
        self.note = note
        self.tint = tint
    }
}

/// A tree in indented lines, with stems drawn from each parent to its children. For a wide tree
/// with many siblings, such as a B-tree, use a drawing in levels.
package struct OutlineTree: View {
    @Environment(\.textScale) private var scale
    let nodes: [OutlineNode]
    let selected: Set<Int>?

    /// The nodes in depth-first order, root first. - selected: the highlighted ones; nil highlights all.
    package init(_ nodes: [OutlineNode], selected: Set<Int>? = nil) {
        self.nodes = nodes
        self.selected = selected
    }

    package var body: some View {
        let step = 24 * scale.figureScale
        // The middle of the card's first line: the note beside it may have several.
        let middle = 9 + 8 * min(scale, 1.6)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(nodes.indices, id: \.self) { index in
                let node = nodes[index]
                HStack(spacing: 0) {
                    ForEach(0..<node.depth, id: \.self) { level in
                        OutlineRail(elbow: level == node.depth - 1, goesOn: goesOn(after: index, level: level + 1), middle: middle)
                            .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                            .frame(width: step)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        chip(node)
                        if let note = node.note { FigureNote(note) }
                    }
                    .padding(.vertical, 4)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Whether, after this node, another sibling still comes at the level, before going back to a
    /// level above.
    private func goesOn(after index: Int, level: Int) -> Bool {
        nodes[(index + 1)...].first { $0.depth <= level }?.depth == level
    }

    private func chip(_ node: OutlineNode) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let lit = selected?.contains(node.id) ?? true
        let tint = node.tint ?? Theme.tertiary
        return FigureTitle(node.title, color: lit ? Theme.text : Theme.secondary, mono: true)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(lit ? 0.16 : 0.04), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.55 : 0.25)))
    }
}

private struct OutlineRail: Shape {
    let elbow: Bool
    let goesOn: Bool
    let middle: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            let x = rect.midX, y = min(middle, rect.midY)
            if goesOn || elbow {
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: goesOn ? rect.maxY : y))
            }
            if elbow {
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: rect.maxX - 3, y: y))
            }
        }
    }
}
