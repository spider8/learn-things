import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Muitas árvores, poucos nós": à esquerda, cada árvore de `n + n + … + n` em miniatura; à direita,
/// a floresta que guarda todas. Cada barra de um nó é um jeito de montá-lo, dividida no `+` do corte.
struct ForestDemo: View {
    typealias Span = ParseForest.Span

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var operands = 4
    @State private var choices: [Span: Int] = [:]
    @State private var hovered: Span?

    var body: some View {
        let forest = ParseForest(operands: operands)
        let trees = forest.trees
        let tree = forest.tree(choosing: choices)
        VStack(alignment: .leading, spacing: 14) {
            controls(forest)
            Columns(split: .fraction(0.36), spacing: 14, stacked: room < 600, trailingFirst: true) {
                DemoPanel {
                    PanelLabel(app.t("the trees, one by one", "as árvores, uma por uma"))
                    miniatures(trees, chosen: tree)
                }
                DemoPanel {
                    PanelLabel(app.t("the forest", "a floresta"), note: app.t("click a bar to choose", "clique numa barra para escolher"))
                    ForestDrawing(forest: forest, tree: tree, hovered: $hovered) { choices[$0] = $1 }
                }
            }
            reading(forest, trees, tree)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: choices)
        .onChange(of: operands) { choices = [:]; hovered = nil }
    }

    private func controls(_ forest: ParseForest) -> some View {
        FlowLayout(spacing: 26, centered: true) {
            HStack(spacing: 8) {
                Text(app.t("Operands", "Operandos")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                Stepper(value: $operands, in: 2...6) {
                    Text("\(operands)").font(.system(size: 13 * scale, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                }
                .controlSize(.demo(scale))
                .accessibilityLabel(app.t("Number of operands", "Número de operandos"))
                .accessibilityValue("\(operands)")
            }
            .fixedSize()
            let trees = ParseForest.treeCount(operands: operands)
            TraceCounter(app.t("trees", "árvores"), one: app.t("tree", "árvore"), trees)
            TraceCounter(app.t("nodes if each tree is kept apart", "nós guardando cada árvore à parte"), trees * (2 * operands - 1), color: TokenPalette.op)
            TraceCounter(app.t("nodes in the forest", "nós na floresta"), forest.nodeCount, color: Theme.link)
        }
    }

    private func reading(_ forest: ParseForest, _ trees: [ParseForest.Tree], _ tree: ParseForest.Tree) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(forest.text(of: tree))
                .font(.system(size: 14 * scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .contentTransition(.opacity)
            Text(hovered.map { span in
                let users = trees.count { $0.keys.contains(span) }
                return app.t("Node \(span.start)–\(span.end) is in \(users) of the \(trees.count) trees.", "O nó \(span.start)–\(span.end) está em \(users) das \(trees.count) árvores.")
            } ?? app.t("Point at a node to see which trees use it.", "Passe o ponteiro num nó para ver que árvores o usam."))
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - As miniaturas

    private func miniatures(_ trees: [ParseForest.Tree], chosen: ParseForest.Tree) -> some View {
        let side: CGFloat = (trees.count > 14 ? 30 : trees.count > 5 ? 46 : 66) * scale
        return FlowLayout(spacing: 5 * scale) {
            ForEach(Array(trees.enumerated()), id: \.offset) { i, tree in
                Button { choices = choices(of: tree) } label: {
                    MiniTree(tree: tree, operands: operands, isChosen: tree == chosen, isLit: hovered.map { tree.keys.contains($0) } ?? false)
                        .frame(width: side, height: side * 0.72)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.t("Tree \(i + 1): ", "Árvore \(i + 1): ") + ParseForest(operands: operands).text(of: tree))
                .accessibilityAddTraits(tree == chosen ? .isSelected : [])
            }
        }
    }

    private func choices(of tree: ParseForest.Tree) -> [Span: Int] {
        let forest = ParseForest(operands: operands)
        return tree.reduce(into: [:]) { result, node in
            if let cut = node.value { result[node.key] = forest.cuts(of: node.key).firstIndex(of: cut) }
        }
    }
}

/// Uma árvore pequena demais para ter texto: só a forma dela.
private struct MiniTree: View {
    let tree: ParseForest.Tree
    let operands: Int
    let isChosen: Bool
    let isLit: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        Canvas { ctx, size in
            let area = CGRect(origin: .zero, size: size).insetBy(dx: 6, dy: 6)
            func point(_ span: ParseForest.Span) -> CGPoint {
                let last = CGFloat(2 * operands - 2)
                return CGPoint(
                    x: area.minX + CGFloat(span.start + span.end - 1) / 2 / last * area.width,
                    y: area.maxY - CGFloat(span.operands - 1) / CGFloat(operands - 1) * area.height
                )
            }
            let color = isChosen ? Theme.link : Theme.figureLine
            for (span, cut) in tree {
                for child in [cut?.left, cut?.right].compactMap({ $0 }) {
                    ctx.stroke(Path { $0.move(to: point(span)); $0.addLine(to: point(child)) }, with: .color(color), lineWidth: isChosen ? 1.8 : 1.1)
                }
                let radius: CGFloat = span.isLeaf ? 1.6 : 2.4
                ctx.fill(Path(ellipseIn: CGRect(origin: point(span), size: .zero).insetBy(dx: -radius, dy: -radius)), with: .color(color))
            }
        }
        .background(isChosen ? Theme.link.opacity(0.2) : isLit ? TokenPalette.number.opacity(0.22) : Theme.node, in: shape)
        .overlay(shape.strokeBorder(isChosen ? Theme.link : isLit ? TokenPalette.number : Theme.edge.opacity(0.6), lineWidth: isChosen ? 2 : 1))
        .contentShape(shape)
    }
}

/// Os nós por tamanho do trecho, da raiz aos `n`, cada um em cima do trecho dele.
private struct ForestDrawing: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let forest: ParseForest
    let tree: ParseForest.Tree
    @Binding var hovered: ParseForest.Span?
    let choose: (ParseForest.Span, Int) -> Void

    private var bar: CGFloat { 14 * scale }
    private var title: CGFloat { 15 * scale }
    private var gap: CGFloat { 20 * scale }

    /// A altura de um nó de `size` operandos: o título e uma barra por corte.
    private func height(_ size: Int) -> CGFloat { size == 1 ? 24 * scale : title + CGFloat(size - 1) * bar + 5 * scale }

    private func top(_ size: Int) -> CGFloat {
        (size..<forest.operands).reduce(0) { $0 + height($1 + 1) + gap }
    }

    var body: some View {
        FillWidth(limit: CGFloat(forest.operands) * 104 * scale) { width in
            let column = width / CGFloat(forest.operands)
            let node = min(column - 6, 92 * scale)
            let total = top(1) + height(1) + 20 * scale
            ZStack(alignment: .topLeading) {
                edges(column: column, node: node)
                ForEach(forest.levels.flatMap { $0 }, id: \.self) { span in
                    box(span, width: node)
                        .position(x: center(span, column), y: top(span.operands) + height(span.operands) / 2)
                }
                ForEach(0..<(2 * forest.operands - 1), id: \.self) { i in
                    Text("\(i)")
                        .font(.system(size: 10 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .position(x: (CGFloat(i) / 2 + 0.5) * column, y: total - 7 * scale)
                }
                ForEach(0..<(forest.operands - 1), id: \.self) { i in
                    Text("+")
                        .font(.system(size: 14 * scale, weight: .bold, design: .monospaced))
                        .foregroundStyle(TokenPalette.op)
                        .position(x: CGFloat(i + 1) * column, y: top(1) + height(1) / 2)
                }
            }
            .frame(width: width, height: total)
        }
    }

    private func center(_ span: ParseForest.Span, _ column: CGFloat) -> CGFloat {
        (CGFloat(span.start + span.end - 1) / 4 + 0.5) * column
    }

    /// Todas as ligações apagadas, e por cima as da árvore escolhida.
    private func edges(column: CGFloat, node: CGFloat) -> some View {
        let links = forest.levels.joined().flatMap { span in
            forest.cuts(of: span).enumerated().flatMap { i, cut in
                [(cut.left, CGFloat(-1)), (cut.right, CGFloat(1))].map { child, side in
                    (path: link(span, i, child, side: side, column: column, node: node), isChosen: tree[span] == .some(cut))
                }
            }
        }
        return Canvas { ctx, _ in
            for link in links where !link.isChosen { ctx.stroke(link.path, with: .color(Theme.edge.opacity(0.45)), lineWidth: 1) }
            for link in links where link.isChosen { ctx.stroke(link.path, with: .color(Theme.link), lineWidth: 2.2) }
        }
        .accessibilityHidden(true)
    }

    private func link(_ span: ParseForest.Span, _ index: Int, _ child: ParseForest.Span, side: CGFloat, column: CGFloat, node: CGFloat) -> Path {
        let y = top(span.operands) + title + (CGFloat(index) + 0.5) * bar
        let end = CGPoint(x: center(child, column), y: top(child.operands))
        return Path { p in
            p.move(to: CGPoint(x: center(span, column) + side * (node / 2 - 3), y: y))
            p.addCurve(to: end, control1: CGPoint(x: end.x, y: y), control2: CGPoint(x: end.x, y: y + (end.y - y) * 0.4))
        }
    }

    private func box(_ span: ParseForest.Span, width: CGFloat) -> some View {
        let isUsed = tree.keys.contains(span)
        let shape = RoundedRectangle(cornerRadius: 6 * scale, style: .continuous)
        let cuts = forest.cuts(of: span)
        return VStack(spacing: 0) {
            if span.isLeaf {
                Text("n").font(.system(size: 14 * scale, weight: .bold, design: .monospaced)).foregroundStyle(TokenPalette.number).frame(maxHeight: .infinity)
            } else {
                Text("S \(span.start)–\(span.end)")
                    .font(.system(size: 10.5 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TokenPalette.nonterminal)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(height: title)
                ForEach(Array(cuts.enumerated()), id: \.offset) { i, cut in
                    Button { choose(span, i) } label: { alternative(span, cut, isChosen: isUsed && tree[span] == .some(cut)) }
                        .buttonStyle(.plain)
                        .frame(height: bar)
                        .accessibilityLabel(app.t("Node \(span.start) to \(span.end), cut at plus \(cut.plus)", "Nó \(span.start) a \(span.end), corte no mais \(cut.plus)"))
                        .accessibilityAddTraits(isUsed && tree[span] == .some(cut) ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }
        }
        .frame(width: span.isLeaf ? min(width, 34 * scale) : width, height: height(span.operands))
        .background(isUsed ? Theme.link.opacity(0.14) : .clear, in: shape)
        .background(Theme.node, in: shape)
        .overlay(shape.strokeBorder(hovered == span ? TokenPalette.number : isUsed ? Theme.link : Theme.edge, lineWidth: isUsed || hovered == span ? 2 : 1))
        .opacity(isUsed || hovered == span ? 1 : 0.75)
        .contentShape(shape)
        .onHover { inside in
            if inside { hovered = span } else if hovered == span { hovered = nil }
        }
    }

    /// Uma barra cortada no `+`: o pedaço da esquerda e o da direita na proporção dos operandos.
    private func alternative(_ span: ParseForest.Span, _ cut: ParseForest.Cut, isChosen: Bool) -> some View {
        GeometryReader { proxy in
            let room = proxy.size.width - 10 * scale - 8
            HStack(spacing: 0) {
                piece(isChosen).frame(width: room * CGFloat(cut.left.operands) / CGFloat(span.operands))
                Text("+").font(.system(size: 10 * scale, weight: .bold, design: .monospaced)).foregroundStyle(isChosen ? Theme.link : Theme.secondary).frame(width: 10 * scale)
                piece(isChosen).frame(width: room * CGFloat(cut.right.operands) / CGFloat(span.operands))
            }
            .padding(.horizontal, 4)
            .frame(maxHeight: .infinity)
        }
        .contentShape(Rectangle())
    }

    private func piece(_ isChosen: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2).fill(isChosen ? Theme.link : Theme.secondary.opacity(0.35)).frame(height: 7 * scale)
    }
}
