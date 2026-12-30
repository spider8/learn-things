import LearnUI
import PieceUI
import SwiftUI

/// Um nó de uma árvore que muda. A `OutlineTree` desenha uma árvore pronta; esta põe e tira nós com
/// animação, traceja o que ninguém escreveu, apaga o que saiu de cena e deixa clicar.
struct DomNode: Identifiable {
    let id: Int
    let depth: Int
    let title: String
    var tint = EngineInk.html
    var lit = true
    var dashed = false
    var strong = false
}

struct DomTree<Beside: View>: View {
    @Environment(\.textScale) private var scale
    let nodes: [DomNode]
    let tap: ((Int) -> Void)?
    let beside: (DomNode) -> Beside

    /// - tap: o que um clique num nó faz. - beside: o que vai ao lado da ficha dele.
    init(_ nodes: [DomNode], tap: ((Int) -> Void)? = nil, @ViewBuilder beside: @escaping (DomNode) -> Beside) {
        self.nodes = nodes
        self.tap = tap
        self.beside = beside
    }

    var body: some View {
        let step = 18 * scale.figureScale
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                HStack(spacing: 0) {
                    ForEach(0..<node.depth, id: \.self) { level in
                        DomRail(elbow: level == node.depth - 1, goesOn: goesOn(after: index, level: level + 1))
                            .stroke(Theme.tertiary.opacity(0.8), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                            .frame(width: step)
                    }
                    HStack(spacing: 7) {
                        if let tap {
                            Button { tap(node.id) } label: { chip(node) }.buttonStyle(.plain)
                        } else {
                            chip(node)
                        }
                        beside(node)
                    }
                    .padding(.vertical, 3)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: tap == nil ? .combine : .contain)
                .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
            }
        }
    }

    private func goesOn(after index: Int, level: Int) -> Bool {
        nodes[(index + 1)...].first { $0.depth <= level }?.depth == level
    }

    private func chip(_ node: DomNode) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Text(node.title)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(node.lit ? Theme.text : Theme.secondary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(node.tint.opacity(node.strong ? 0.34 : node.lit ? 0.16 : 0.03), in: shape)
            .overlay(shape.strokeBorder(node.tint.opacity(node.strong ? 1 : node.lit ? 0.6 : 0.3),
                                        style: StrokeStyle(lineWidth: node.strong ? 1.8 : 1, dash: node.dashed ? [4, 3] : [])))
            .contentShape(shape)
    }
}

extension DomTree where Beside == EmptyView {
    init(_ nodes: [DomNode], tap: ((Int) -> Void)? = nil) {
        self.init(nodes, tap: tap) { _ in EmptyView() }
    }
}

private struct DomRail: Shape {
    let elbow: Bool
    let goesOn: Bool

    func path(in rect: CGRect) -> Path {
        Path { path in
            let x = rect.midX
            if goesOn || elbow {
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: goesOn ? rect.maxY : rect.midY))
            }
            if elbow {
                path.move(to: CGPoint(x: x, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.midY))
            }
        }
    }
}

/// Um trecho de código numa ficha: um token, uma tag, uma declaração.
struct CodeChip: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint = EngineInk.html
    var lit = true
    var dashed = false
    var strong = false

    init(_ text: String, tint: Color = EngineInk.html, lit: Bool = true, dashed: Bool = false, strong: Bool = false) {
        self.text = text
        self.tint = tint
        self.lit = lit
        self.dashed = dashed
        self.strong = strong
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: strong ? .bold : .medium, design: .monospaced))
            .foregroundStyle(lit ? Theme.text : Theme.secondary)
            .lineLimit(3)
            // Uma etiqueta curta não tem onde quebrar: apertada, um `b` cortado parecia outra letra.
            .fixedSize(horizontal: text.count <= 8, vertical: false)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(tint.opacity(strong ? 0.32 : lit ? 0.14 : 0.03), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(strong ? 1 : lit ? 0.5 : 0.25), style: StrokeStyle(lineWidth: strong ? 1.6 : 1, dash: dashed ? [4, 3] : [])))
    }
}

/// O nome de uma parte da figura, em cima dela.
struct PartLabel: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint = Theme.secondary

    init(_ text: String, tint: Color = Theme.secondary) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(tint)
            .fixedSize(horizontal: false, vertical: true)
    }
}
