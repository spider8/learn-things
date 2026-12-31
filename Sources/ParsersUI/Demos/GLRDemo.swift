import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "The stack splits and rejoins": GLR over `E → E "+" E | E "*" E | num`. Each node is a state in
/// the column of the tokens read so far; each line is a piece of tree stacked between two states.
struct GLRDemo: View {
    typealias Node = GLRTrace.Node

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var source = "1 + 2 * 3"
    @State private var precedence = false
    @State private var step = 0
    /// The nodes of the ordinary stack that the learner chose to view.
    @State private var picked: [Node]?
    @State private var traces = BoundedCache<String, GLRTrace>(capacity: 12)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "1 * 2 + 3", "1 + 2 + 3", "1 + 2", "1 + + 2"], limit: GLRTrace.limit)
            FlowLayout(spacing: 16, centered: true) {
                ForEach(Array(["E → E \"+\" E", "E → E \"*\" E", "E → num"].enumerated()), id: \.offset) { i, rule in
                    Text("\(Text("r\(i + 1)").foregroundStyle(TokenPalette.op)) \(rule)")
                        .font(.system(size: 12.5 * scale, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.text)
                }
                Toggle(app.t("declare precedence", "declarar precedência"), isOn: $precedence)
                    .toggleStyle(.namedSwitch)
                    .controlSize(.demo(scale))
                    .font(.system(size: 12 * scale))
                    .fixedSize()
            }
            if let trace {
                TraceSteps(step: $step, messages: trace.steps.map(\.message), kind: { kind(trace.steps[$0]) }) { step in
                    let now = trace.steps[step]
                    let route = picked.map { path in now.stacks.contains(path) ? path : [] } ?? now.path
                    VStack(alignment: .leading, spacing: 14) {
                        GraphStack(trace: trace, step: now, route: route) { pick($0, in: now.stacks) }
                        Columns(split: .trailing(300 * scale), spacing: 14, stacked: room < 640) {
                            stacks(now)
                            DemoPanel {
                                PanelLabel("ACTION", note: app.t("s3: push, go to 3 · r1: reduce by rule 1", "s3: empilha, vai ao 3 · r1: reduz pela regra 1"))
                                ActionGrid(trace: trace, cells: now.cells).frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            } else {
                DemoFailure(message: app.t("The tables couldn't be built.", "Não foi possível montar as tabelas."))
            }
        }
        .onChange(of: source) { step = 0; picked = nil }
        .onChange(of: precedence) { step = 0; picked = nil }
        .onChange(of: step) { picked = nil }
    }

    private var trace: GLRTrace? {
        guard let table = try? app.engine.automaton(GuideEngine.ambiguousSums) else { return nil }
        return traces.value(for: "\(source) \(precedence) \(app.language)") {
            GLRTrace(source, table: table, precedence: precedence, language: app.language)
        }
    }

    private func kind(_ step: GLRTrace.Step) -> StepKind {
        switch step.kind {
        case .accept: .accept
        case .reject, .die: .error
        default: .other
        }
    }

    // MARK: - As pilhas comuns

    /// A branch that serves more than one stack shows one per click, and then none.
    private func pick(_ edge: GLRTrace.PlacedEdge, in stacks: [[Node]]) {
        let through = stacks.filter { zip($0, $0.dropFirst()).contains { $0 == edge.to && $1 == edge.from } }
        let next = picked.flatMap(through.firstIndex).map { $0 + 1 } ?? 0
        picked = through.indices.contains(next) ? through[next] : nil
    }

    private func stacks(_ now: GLRTrace.Step) -> some View {
        let stacks = now.stacks
        return DemoPanel {
            PanelLabel(app.t("the plain stacks in the graph", "as pilhas comuns do grafo"), note: "\(stacks.count)")
            ForEach(stacks, id: \.self) { stack in
                Button { picked = picked == stack ? nil : stack } label: {
                    HStack(spacing: 4) {
                        ForEach(stack, id: \.self) { node in
                            Text("\(node.state)")
                                .font(.system(size: 13 * scale, weight: .bold, design: .monospaced))
                                .foregroundStyle(node == stack.last ? Theme.onLink : Theme.text)
                                .frame(minWidth: 24 * scale, minHeight: 22 * scale)
                                .background(node == stack.last ? Theme.link : Theme.fillHover, in: RoundedRectangle(cornerRadius: 4))
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(5)
                    .background(picked == stack ? TokenPalette.number.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(picked == stack ? TokenPalette.number : Theme.hairline))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.t("Stack ", "Pilha ") + stack.map { "\($0.state)" }.joined(separator: ", "))
            }
            Text(app.t("Bottom on the left, top on the right. Click one to see it in the graph.", "Fundo à esquerda, topo à direita. Clique numa para vê-la no grafo."))
                .font(.system(size: 11 * scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The graph: columns are tokens read, lanes separate the branches.
private struct GraphStack: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let trace: GLRTrace
    let step: GLRTrace.Step
    /// The highlighted nodes: the reduction's path or the chosen stack.
    let route: [GLRTrace.Node]
    let pick: (GLRTrace.PlacedEdge) -> Void

    private var lanes: Int {
        1 + (trace.steps.flatMap { step in step.nodes.map(\.lane) + step.edges.map(\.lane) }.max() ?? 0)
    }

    var body: some View {
        let columns = trace.tokens.count + 1
        let lane = 62 * scale
        let head = 30 * scale
        FillWidth(limit: CGFloat(columns) * 132 * scale) { width in
            let side = width / CGFloat(columns)
            let radius = min(15 * scale, side * 0.3)
            let place = { (node: GLRTrace.Node) -> CGPoint in
                let row = step.nodes.first { $0.node == node }?.lane ?? 0
                return CGPoint(x: (CGFloat(node.position) + 0.5) * side, y: head + (CGFloat(row) + 0.6) * lane)
            }
            ZStack(alignment: .topLeading) {
                ForEach(trace.tokens.indices, id: \.self) { i in token(i).position(x: CGFloat(i + 1) * side, y: head / 2) }
                ForEach(step.edges) { edge in
                    let from = place(edge.to), to = place(edge.from)
                    let y = head + (CGFloat(edge.lane) + 0.6) * lane
                    let isLit = isOnRoute(edge)
                    let line = StackEdge(from: CGPoint(x: from.x + radius, y: from.y), to: CGPoint(x: to.x - radius, y: to.y), level: y, turn: min(side * 0.4, 34 * scale))
                    line.stroke(isLit ? TokenPalette.number : Theme.figureLine.opacity(0.7), style: StrokeStyle(lineWidth: isLit ? 3 : 1.6, lineCap: .round))
                        .contentShape(line.stroke(style: StrokeStyle(lineWidth: 22 * scale, lineCap: .round)))
                        .onTapGesture { pick(edge) }
                        .pointerStyle(.link)
                        .transition(.opacity)
                        .zIndex(isLit ? 0 : -1)
                    label(edge, isLit: isLit)
                        .frame(maxWidth: to.x - from.x + side * 0.5)
                        .fixedSize()
                        .position(x: (from.x + to.x) / 2, y: y - (edge.trees.count > 1 ? 17 : 10) * scale)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
                ForEach(step.nodes) { placed in
                    node(placed.node, radius: radius).position(place(placed.node)).transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: width, height: head + CGFloat(lanes) * lane, alignment: .topLeading)
        }
        .padding(.vertical, 8)
        .inset()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Stack drawn as a graph", "Pilha em forma de grafo"))
        .accessibilityValue(step.edges.map { edge in
            app.t("state \(edge.from.state) over \(edge.to.state), holding ", "estado \(edge.from.state) sobre \(edge.to.state), com ") + edge.trees.joined(separator: app.t(" or ", " ou "))
        }.joined(separator: "; "))
    }

    private func isOnRoute(_ edge: GLRTrace.PlacedEdge) -> Bool {
        zip(route, route.dropFirst()).contains { ($0 == edge.from && $1 == edge.to) || ($0 == edge.to && $1 == edge.from) }
    }

    private func token(_ i: Int) -> some View {
        let text = trace.tokens[i]
        let color = text.allSatisfy(\.isNumber) ? TokenPalette.number : TokenPalette.op
        return Text(text)
            .font(.system(size: 15 * scale, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(i == step.consumed ? Theme.link : color.opacity(0.4), lineWidth: i == step.consumed ? 2 : 1))
            .opacity(i < step.consumed ? 0.45 : 1)
    }

    private func label(_ edge: GLRTrace.PlacedEdge, isLit: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(edge.trees, id: \.self) { tree in
                Text(tree)
                    .font(.system(size: 10.5 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(edge.trees.count > 1 ? TokenPalette.op : isLit ? TokenPalette.number : Theme.text)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 3)
        .background(Theme.inset.opacity(0.01))
    }

    private func node(_ node: GLRTrace.Node, radius: CGFloat) -> some View {
        let isTop = step.tops.contains(node)
        let isFresh = step.fresh == node
        let isLit = route.contains(node)
        return Text("\(node.state)")
            .font(.system(size: 14 * scale, weight: .bold, design: .monospaced))
            .foregroundStyle(isTop ? Theme.onLink : Theme.text)
            .frame(width: 2 * radius, height: 2 * radius)
            .background(isTop ? Theme.link : Theme.node, in: Circle())
            .overlay(Circle().strokeBorder(isLit ? TokenPalette.number : isTop ? Theme.link : Theme.figureLine, lineWidth: isLit ? 3 : 1.6))
            .overlay { if isFresh { Circle().strokeBorder(Theme.link, lineWidth: 1.5).padding(-4) } }
    }
}

/// An edge that leaves a node, runs along its lane and enters the other.
private struct StackEdge: Shape {
    var from: CGPoint
    var to: CGPoint
    var level: CGFloat
    let turn: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData>, CGFloat> {
        get { .init(.init(from.animatableData, to.animatableData), level) }
        set { from.animatableData = newValue.first.first; to.animatableData = newValue.first.second; level = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let bend = min(turn, (to.x - from.x) / 2)
        return Path { p in
            p.move(to: from)
            p.addCurve(to: CGPoint(x: from.x + bend, y: level), control1: CGPoint(x: from.x + bend / 2, y: from.y), control2: CGPoint(x: from.x + bend / 2, y: level))
            p.addLine(to: CGPoint(x: to.x - bend, y: level))
            p.addCurve(to: to, control1: CGPoint(x: to.x - bend / 2, y: level), control2: CGPoint(x: to.x - bend / 2, y: to.y))
        }
    }
}

/// The ACTION table, with the two actions of each conflict in the same cell.
private struct ActionGrid: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let trace: GLRTrace
    let cells: [GLRTrace.Cell]

    private static let terms = ["num", "+", "*", "$"]

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                ForEach(Self.terms, id: \.self) { ParseTableCellView(text: $0, tone: .header) }
            }
            ForEach(0..<trace.table.stateCount, id: \.self) { state in
                GridRow {
                    ParseTableCellView(text: "\(state)", tone: cells.contains { $0.state == state } ? .axis : .header)
                    ForEach(Self.terms, id: \.self) { cell(state, $0) }
                }
            }
        }
        .fixedSize()
        .motionSafeAnimation(.easeOut(duration: 0.15), value: cells)
    }

    private func cell(_ state: Int, _ term: String) -> some View {
        let all = trace.table.actions(in: state, on: term)
        let kept = trace.followed(in: state, on: term)
        let isHot = cells.contains { $0.state == state && $0.term == term }
        let hasConflict = all.count > 1
        return ParseTableCellView(
            text: kept.isEmpty ? "·" : kept.map(\.label).joined(separator: " "),
            tone: isHot ? .hot : all.isEmpty ? .empty : .body,
            color: hasConflict ? TokenPalette.op : Theme.text, bold: hasConflict
        )
        .overlay {
            if hasConflict { Rectangle().strokeBorder(TokenPalette.op, style: StrokeStyle(lineWidth: 1.5, dash: kept.count == 1 ? [3, 2] : [])) }
        }
        .help(hasConflict ? app.t("two actions: a conflict", "duas ações: um conflito") : "")
    }
}
