import SwiftUI

/// Um nó de uma árvore de filhos por baixo: um plano de consulta, o DOM.
package struct OutlineNode: Identifiable {
    package let id: Int
    let depth: Int
    let title: String
    let note: String?
    let tint: Color?

    /// - id: único na árvore; em geral a ordem do nó.
    package init(_ id: Int, depth: Int, _ title: String, note: String? = nil, tint: Color? = nil) {
        self.id = id
        self.depth = depth
        self.title = title
        self.note = note
        self.tint = tint
    }
}

/// Uma árvore em linhas recuadas, com as hastes desenhadas de cada pai aos filhos. Para uma árvore
/// larga com muitos irmãos, como uma árvore B, use um desenho em níveis.
package struct OutlineTree: View {
    @Environment(\.textScale) private var scale
    let nodes: [OutlineNode]
    let selected: Set<Int>?

    /// Os nós em profundidade, a raiz primeiro. - selected: os acesos; nulo acende todos.
    package init(_ nodes: [OutlineNode], selected: Set<Int>? = nil) {
        self.nodes = nodes
        self.selected = selected
    }

    package var body: some View {
        let step = 24 * scale.figureScale
        // O meio da primeira linha da ficha: a nota ao lado pode ter várias.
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

    /// Se, depois deste nó, ainda vem um irmão no nível, antes de voltar a um nível de cima.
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
