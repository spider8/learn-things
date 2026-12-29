import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// Todas as árvores de `8 - 3 - 2 - …` pela gramática ingênua, em miniatura e com o valor de cada uma.
struct ReadingsFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State var count = 3
    @State var op = "-"
    @State var layered = false
    @State private var selected = 0

    private static let operands = [8, 3, 2, 1, 4, 5]
    private static let totals = [1, 2, 5, 14, 42]

    var body: some View {
        let operands = Array(Self.operands.prefix(count + 1))
        let readings = layered ? [Readings.layered(operands, op)] : Readings.all(operands, op)
        let chosen = min(selected, readings.count - 1)
        let values = readings.compactMap(\.arithmeticValue)
        VStack(alignment: .leading, spacing: 16) {
            FlowLayout(spacing: 14, centered: true) {
                Stepper(value: $count, in: 1...5) {
                    Text(app.language.many(count, "operator", "operators", "operador", "operadores"))
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                }
                .fixedSize()
                .accessibilityLabel(app.t("Number of operators", "Número de operadores"))
                .accessibilityValue("\(count)")
                Picker(app.t("Operator", "Operador"), selection: $op) { Text("-").tag("-"); Text("+").tag("+") }
                    .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
                Picker(app.t("Grammar", "Gramática"), selection: $layered) {
                    Text(app.t("naive grammar", "gramática ingênua")).tag(false)
                    Text(app.t("in layers", "em camadas")).tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
            }
            .controlSize(.demo(scale))
            .frame(maxWidth: .infinity)
            Text(operands.map(String.init).joined(separator: " \(op) "))
                .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .frame(maxWidth: .infinity)
            StepMessage(html: message(readings.count, values), reserving: [message(42, [1, 2])])
            Columns(split: .fraction(0.62), stacked: room < 600) {
                DemoPanel {
                    PanelLabel(app.t("Trees by number of operators", "Árvores por número de operadores"))
                    bars
                    PanelLabel(app.language.many(readings.count, "tree", "trees", "árvore", "árvores"), note: app.t("the number is the value of each", "o número é o valor de cada uma"))
                    FlowLayout(spacing: 6) {
                        ForEach(Array(readings.enumerated()), id: \.offset) { i, tree in
                            Button { selected = i } label: { TreeThumbnail(tree: tree, value: tree.arithmeticValue ?? 0, selected: i == chosen, small: readings.count > 14) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(tree.arithmeticText()) = \(tree.arithmeticValue ?? 0)")
                                .accessibilityAddTraits(i == chosen ? .isSelected : [])
                        }
                    }
                }
                DemoPanel {
                    TreeView(roots: [readings[chosen]], name: app.t("The chosen tree", "A árvore escolhida"), reserving: TreeView.size(of: [Readings.all(Array(Self.operands.prefix(4)), op)].flatMap { $0.map { [$0] } }))
                    Text("\(readings[chosen].arithmeticText()) = \(readings[chosen].arithmeticValue ?? 0)")
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: count)
        .onChange(of: count) { selected = 0 }
        .onChange(of: layered) { selected = 0 }
    }

    /// Quantas árvores cada quantidade de operadores dá.
    private var bars: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(Self.totals.indices, id: \.self) { i in
                let on = i + 1 == count, total = layered ? 1 : Self.totals[i]
                Button { count = i + 1 } label: {
                    VStack(spacing: 3) {
                        Text("\(total)").foregroundStyle(on ? Theme.link : Theme.secondary)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(on ? Theme.link : Theme.link.opacity(0.28))
                            .frame(width: 24, height: max(3, CGFloat(total) / 42 * 64))
                        Text("\(i + 1)").foregroundStyle(Theme.secondary)
                    }
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.t("\(app.language.many(i + 1, "operator", "operators", "operador", "operadores")): \(app.language.many(total, "tree", "trees", "árvore", "árvores"))", "\(app.language.many(i + 1, "operator", "operators", "operador", "operadores")): \(app.language.many(total, "tree", "trees", "árvore", "árvores"))"))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 102 * min(scale, 1.4), alignment: .bottom)
    }

    private func message(_ count: Int, _ values: [Int]) -> String {
        if layered { return app.t("In layers, the right side of the operator can’t hold another one like it: only the tree that groups to the left is left.", "Em camadas, a direita do operador não pode ter outro igual: só resta a árvore que agrupa à esquerda.") }
        let distinct = Set(values).count
        if count == 1 { return app.t("With one operator there’s a single tree, and no ambiguity shows up.", "Com um operador há uma árvore só, e a ambiguidade não aparece.") }
        return distinct == 1
            ? app.t("\(count) trees, and all are worth \(values[0]): the result doesn’t give the ambiguity away.", "\(count) árvores, e todas valem \(values[0]): o resultado não denuncia a ambiguidade.")
            : app.t("\(count) trees and \(distinct) different values, all accepted by the same grammar.", "\(count) árvores e \(distinct) valores diferentes, todas aceitas pela mesma gramática.")
    }
}

/// Uma árvore em miniatura: só a forma, com o valor embaixo.
private struct TreeThumbnail: View {
    @Environment(\.textScale) private var scale
    let tree: GuideTree
    let value: Int
    let selected: Bool
    let small: Bool

    var body: some View {
        let layout = TreeLayout(roots: [tree])
        let box = CGSize(width: (small ? 38 : 54) * min(scale, 1.4), height: (small ? 30 : 44) * min(scale, 1.4))
        let zoom = min(box.width / max(layout.size.width, 1), box.height / max(layout.size.height, 1))
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        VStack(spacing: 3) {
            Canvas { context, size in
                let left = (size.width - layout.size.width * zoom) / 2
                func place(_ point: CGPoint) -> CGPoint { CGPoint(x: left + point.x * zoom, y: point.y * zoom + 2) }
                for edge in layout.edges {
                    var line = Path()
                    line.move(to: place(edge.from))
                    line.addLine(to: place(edge.to))
                    context.stroke(line, with: .color(Theme.secondary.opacity(0.7)), lineWidth: 1)
                }
                for node in layout.nodes {
                    let center = place(CGPoint(x: node.x, y: node.y + node.height / 2)), r: CGFloat = small ? 2.2 : 3
                    context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)), with: .color(KindColor.of(node.tree.kind)))
                }
            }
            .frame(width: box.width, height: box.height + 4)
            Text("\(value)").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(selected ? Theme.link : Theme.text)
        }
        .padding(4)
        .background(selected ? Theme.link.opacity(0.2) : Theme.fill, in: shape)
        .overlay(shape.strokeBorder(selected ? Theme.link : .clear, lineWidth: 1.6))
    }
}
