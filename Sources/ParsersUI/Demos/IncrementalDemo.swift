import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "What comes back and what gets redone": the tree before and the one after an edit. A reused
/// subtree leaves its old place and goes to the new one; the nodes the parser created appear
/// filled.
struct IncrementalDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var text = edits[0]
    @State private var step = 0
    @State private var runs = BoundedCache<String, Result<IncrementalReparse, DemoError>>(capacity: 12)

    private static let original = "f(1, 2); g(3); h(4 + 5);"
    private static let edits = ["f(1, 2); g(30); h(4 + 5);", "f(1, 2); g(3); h(4 + 5 + 6);", "/* f(1, 2); g(3); h(4 + 5);"]
    static let limit = TypingLimit.characters(44)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(
                text: $text, presets: Self.edits, label: app.t("Text after the edit", "Texto depois da edição"),
                limit: Self.limit
            )
            switch run {
            case .success(let run):
                TraceSteps(step: $step, messages: run.steps.map(\.message), kind: { run.steps[$0].kind == .done ? .accept : .other }) { step in
                    VStack(alignment: .leading, spacing: 12) {
                        questions(run.steps[step])
                        TwoTrees(run: run, step: step, before: source(Self.original, run.oldTokens, changed: removed(run), color: Theme.fail), after: source(text, run.newTokens, changed: run.edited, color: Theme.link))
                        FlowLayout(spacing: 26, centered: true) {
                            TraceCounter(app.t("reused", "reaproveitados"), one: app.t("reused", "reaproveitado"), run.steps[step].reused.count, color: Theme.pass)
                            TraceCounter(app.t("rebuilt", "refeitos"), one: app.t("rebuilt", "refeito"), run.steps[step].rebuilt.count, color: Theme.link)
                            TraceCounter(app.t("nodes in the new tree", "nós na árvore nova"), one: app.t("node in the new tree", "nó na árvore nova"), run.after.subtreeCount, color: Theme.secondary)
                            TraceLegend(entries: [
                                (app.t("reused", "reaproveitado"), Theme.pass, false), (app.t("rebuilt", "refeito"), Theme.link, false),
                                (app.t("opened or dropped", "aberto ou descartado"), Theme.fail, true),
                            ])
                        }
                    }
                }
            case .failure(let failure): DemoFailure(message: failure.message)
            }
        }
        .onChange(of: text) { step = 0 }
    }

    /// The error message in the figure's place: a half-finished text is normal for someone who is typing.
    private var run: Result<IncrementalReparse, DemoError> {
        runs.value(for: "\(text) \(app.language)") {
            do {
                return .success(try IncrementalReparse(old: Self.original, new: text, table: app.engine.automaton(IncrementalReparse.grammar), language: app.language))
            } catch {
                return .failure(DemoError(message: (error as? IncrementalReparse.Failure)?.message ?? error.localizedDescription))
            }
        }
    }

    private struct DemoError: Error { let message: String }

    private func removed(_ run: IncrementalReparse) -> Range<Int> {
        run.edited.lowerBound..<(run.oldTokens.count - (run.newTokens.count - run.edited.upperBound))
    }

    /// The text with the changed tokens in their color.
    private func source(_ text: String, _ tokens: [IncrementalReparse.Token], changed: Range<Int>, color: Color) -> AttributedString {
        var shown = AttributedString(text)
        for token in tokens[changed] {
            let start = shown.index(shown.startIndex, offsetByCharacters: token.start)
            let end = shown.index(start, offsetByCharacters: token.text.count)
            shown[start..<end].foregroundColor = color
            shown[start..<end].underlineStyle = .single
        }
        return shown
    }

    // MARK: - The three questions

    private func questions(_ now: IncrementalReparse.Step) -> some View {
        FlowLayout(spacing: 8, centered: true) {
            question(app.t("same text?", "mesmo texto?"), now.sameText)
            question(app.t("same parser state?", "mesmo estado do parser?"), now.sameState)
            question(app.t("same next token?", "mesmo token seguinte?"), now.sameNext)
        }
    }

    private func question(_ text: String, _ answer: IncrementalReparse.Answer) -> some View {
        let color = answer == .yes ? Theme.pass : answer == .no ? Theme.fail : Theme.secondary
        return HStack(spacing: 6) {
            Image(systemName: answer == .yes ? "checkmark.circle.fill" : answer == .no ? "xmark.circle.fill" : "circle.dashed").accessibilityRemoveTraits(.isSelected).foregroundStyle(color)
            Text(text).foregroundStyle(answer == .notAsked ? Theme.secondary : Theme.text)
        }
        .font(.system(size: 12 * scale, weight: .medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(answer == .notAsked ? 0.05 : 0.16), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(answer == .notAsked ? 0.25 : 0.7)))
        .accessibilityElement(children: .combine)
        .accessibilityValue(answer == .yes ? app.t("yes", "sim") : answer == .no ? app.t("no", "não") : app.t("not asked", "não perguntada"))
    }
}

/// The two trees in a single drawing, so a node can go from one to the other.
private struct TwoTrees: View {
    typealias Node = IncrementalReparse.Node

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let run: IncrementalReparse
    let step: Int
    let before: AttributedString
    let after: AttributedString

    /// A node in its place, measured in leaf columns and height rows.
    private struct Spot { let node: Node; let parent: Int?; let column: CGFloat; let row: Int; let span: Int }

    private struct Plan {
        var spots: [Int: Spot] = [:]
        var order: [Int] = []
        var columns = 0
        var rows: Int { (spots.values.map(\.row).max() ?? 0) + 1 }

        init(_ root: Node) {
            _ = visit(root, parent: nil, row: 0)
            columns = max(columns, 1)
        }

        private mutating func visit(_ node: Node, parent: Int?, row: Int) -> CGFloat {
            order.append(node.id)
            let first = columns
            let centers = node.children.map { visit($0, parent: node.id, row: row + 1) }
            if centers.isEmpty { columns += 1 }
            let column = centers.isEmpty ? CGFloat(first) + 0.5 : (centers[0] + centers[centers.count - 1]) / 2
            spots[node.id] = Spot(node: node, parent: parent, column: column, row: row, span: columns - first)
            return column
        }
    }

    var body: some View {
        let old = Plan(run.before), new = Plan(run.after)
        let isStacked = room < 660
        let least = CGFloat(max(old.columns, new.columns)) * 34 * scale
        FillWidth(limit: 1000 * scale) { width in
            let pane = max(isStacked ? width : (width - 20) / 2, least)
            let title = 42 * scale
            let line = 40 * scale
            let height = { (plan: Plan) in title + CGFloat(plan.rows) * line }
            let origin = isStacked ? CGPoint(x: 0, y: height(old) + 14) : CGPoint(x: pane + 20, y: 0)
            let total = isStacked ? CGSize(width: pane, height: origin.y + height(new)) : CGSize(width: 2 * pane + 20, height: max(height(old), height(new)))
            let place = Placement(oldSide: pane / CGFloat(old.columns), newSide: pane / CGFloat(new.columns), title: title, line: line, origin: origin)
            ScrollView(.horizontal, showsIndicators: total.width > width) {
                ZStack(alignment: .topLeading) {
                    header(app.t("before", "antes"), before).frame(width: pane, alignment: .leading)
                    header(app.t("after", "depois"), after).frame(width: pane, alignment: .leading).offset(x: origin.x, y: origin.y)
                    drawing(old, new, place)
                }
                .frame(width: total.width, height: total.height, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .frame(width: width)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Tree before and after the edit", "Árvore antes e depois da edição"))
        .accessibilityValue(run.after.outline)
    }

    private struct Placement {
        let oldSide: CGFloat
        let newSide: CGFloat
        let title: CGFloat
        let line: CGFloat
        let origin: CGPoint

        func old(_ spot: Spot) -> CGPoint { CGPoint(x: spot.column * oldSide, y: title + (CGFloat(spot.row) + 0.5) * line) }
        func new(_ spot: Spot) -> CGPoint { CGPoint(x: origin.x + spot.column * newSide, y: origin.y + title + (CGFloat(spot.row) + 0.5) * line) }
    }

    private func header(_ title: String, _ text: AttributedString) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            LabelText(title)
            Text(text)
                .font(.system(size: 12 * scale, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder private func drawing(_ old: Plan, _ new: Plan, _ place: Placement) -> some View {
        let now = run.steps[step]
        let opened = Set(run.steps[...step].filter { $0.kind == .open || $0.kind == .drop }.compactMap(\.candidate))
        let present = now.reused.union(now.rebuilt)
        let spot = { (id: Int) -> CGPoint in
            if now.reused.contains(id), let there = new.spots[id] { return place.new(there) }
            return old.spots[id].map(place.old) ?? new.spots[id].map(place.new) ?? .zero
        }
        // The trail at the old place of whatever has already gone to the new tree.
        ForEach(old.order.filter(now.reused.contains), id: \.self) { id in
            if let here = old.spots[id] {
                if let parent = here.parent.flatMap({ old.spots[$0] }) { line(place.old(parent), place.old(here), Theme.edge.opacity(0.5), dashed: true) }
                ghost(here, side: place.oldSide).position(place.old(here))
            }
        }
        ForEach(old.order, id: \.self) { id in
            if let parent = old.spots[id]?.parent, now.reused.contains(id) == now.reused.contains(parent) {
                line(spot(parent), spot(id), now.reused.contains(id) ? Theme.pass.opacity(0.8) : Theme.edge, dashed: false)
            }
        }
        ForEach(new.order, id: \.self) { id in
            if let parent = new.spots[id]?.parent, now.rebuilt.contains(parent), present.contains(id) {
                line(spot(parent), spot(id), Theme.link.opacity(0.8), dashed: false).transition(.opacity)
            }
        }
        ForEach(old.order, id: \.self) { id in
            if let here = old.spots[id] {
                let isReused = now.reused.contains(id)
                box(isReused ? new.spots[id] ?? here : here, side: isReused ? place.newSide : place.oldSide, look: isReused ? .reused : opened.contains(id) ? .opened : .plain, isAsked: now.candidate == id)
                    .position(spot(id))
            }
        }
        ForEach(new.order.filter(now.rebuilt.contains), id: \.self) { id in
            if let here = new.spots[id] {
                box(here, side: place.newSide, look: .rebuilt, isAsked: now.built == id).position(place.new(here)).transition(.scale(scale: 0.5).combined(with: .opacity))
            }
        }
    }

    private enum Look { case plain, opened, reused, rebuilt }

    private func line(_ from: CGPoint, _ to: CGPoint, _ color: Color, dashed: Bool) -> some View {
        TraceArrow(from: CGPoint(x: from.x, y: from.y + 11 * scale), to: CGPoint(x: to.x, y: to.y - 11 * scale), head: 0)
            .stroke(color, style: StrokeStyle(lineWidth: 1.4, dash: dashed ? [3, 3] : []))
    }

    private func ghost(_ spot: Spot, side: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.edge, style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: width(spot, side), height: 22 * scale)
    }

    private func width(_ spot: Spot, _ side: CGFloat) -> CGFloat {
        min(CGFloat(spot.node.label.count) * 7 * scale + 12, CGFloat(spot.span) * side - 3)
    }

    private func box(_ spot: Spot, side: CGFloat, look: Look, isAsked: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5)
        let color: Color = switch look {
        case .plain: Theme.figureLine
        case .opened: Theme.fail
        case .reused: Theme.pass
        case .rebuilt: Theme.link
        }
        return Text(spot.node.label)
            .font(.system(size: 11.5 * scale, weight: .semibold, design: .monospaced))
            .foregroundStyle(look == .rebuilt ? Theme.onLink : Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(width: width(spot, side), height: 22 * scale)
            .background(look == .rebuilt ? Theme.link : color.opacity(look == .plain ? 0.04 : 0.16), in: shape)
            .background(Theme.node, in: shape)
            .overlay(shape.strokeBorder(color.opacity(look == .plain ? 0.6 : 1), style: StrokeStyle(lineWidth: 1.3, dash: look == .opened ? [3, 2] : [])))
            .overlay { if isAsked { RoundedRectangle(cornerRadius: 8).strokeBorder(TokenPalette.number, lineWidth: 2.5).padding(-4) } }
            .opacity(look == .opened && !isAsked ? 0.6 : 1)
    }
}
