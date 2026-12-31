import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Draws a syntax diagram, magnified by `zoom`.
struct RailroadView: View {
    @Environment(CourseModel.self) private var app
    let diagram: RailroadDiagram
    /// What the drawing says, in EBNF, for the screen reader.
    let ebnf: String
    var zoom: CGFloat = 1
    var onRule: ((String) -> Void)?

    /// The drawing's text is 12 pt; at this scale it reaches 10 pt, the smallest in the app.
    static let readable: CGFloat = 10 / 12

    var body: some View {
        let grow = CGAffineTransform(scaleX: zoom, y: zoom)
        Canvas { ctx, _ in
            let rail = Theme.secondary.opacity(0.8)
            let line = StrokeStyle(lineWidth: 1.4 * zoom, lineCap: .round, lineJoin: .round)
            for stroke in diagram.strokes {
                ctx.stroke(path(stroke).applying(grow), with: .color(rail), style: line)
            }
            for arrow in diagram.arrows {
                var p = Path()
                p.addLines(arrow)
                ctx.stroke(p.applying(grow), with: .color(rail), style: line)
            }
            for box in diagram.boxes {
                let rect = box.rect.applying(grow)
                let (color, radius): (Color, CGFloat) = switch box.kind {
                case .terminal: (TokenPalette.string, rect.height / 2)
                case .nonterminal: (TokenPalette.nonterminal, 4 * zoom)
                case .special: (TokenPalette.keyword, 7 * zoom)
                }
                let shape = Path(roundedRect: rect, cornerRadius: radius)
                ctx.fill(shape, with: .color(Theme.node))
                ctx.fill(shape, with: .color(color.opacity(0.14)))
                ctx.stroke(shape, with: .color(color.opacity(0.7)), lineWidth: 1.2 * zoom)
                let text = Text(box.label).font(.system(size: 12 * zoom, design: .monospaced)).foregroundStyle(color)
                ctx.draw(text, at: CGPoint(x: rect.midX, y: rect.midY))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(app.t("Syntax diagram", "Diagrama de sintaxe"))
        .accessibilityValue(ebnf)
        .frame(width: diagram.size.width * zoom, height: diagram.size.height * zoom)
        .overlay(alignment: .topLeading) {
            if let onRule {
                ForEach(Array(diagram.boxes.enumerated()), id: \.offset) { _, box in
                    if box.kind == .nonterminal {
                        let rect = box.rect.applying(grow)
                        let name = app.t("Go to rule \(box.label)", "Ir para a regra \(box.label)")
                        Button { onRule(box.label) } label: {
                            Color.clear
                                .frame(width: rect.width, height: rect.height)
                                .contentShape(Rectangle())
                        }
                            .buttonStyle(.plain)
                            .help(name)
                            .accessibilityLabel(name)
                            .offset(x: rect.minX, y: rect.minY)
                    }
                }
            }
        }
    }

    private func path(_ steps: [RailroadStep]) -> Path {
        var p = Path()
        for step in steps {
            switch step {
            case .move(let pt): p.move(to: pt)
            case .line(let pt): p.addLine(to: pt)
            case .turn(let corner, let to): p.addArc(tangent1End: corner, tangent2End: to, radius: 10)
            }
        }
        return p
    }
}

/// A diagram at the size the width allows, left-aligned and magnified up to `limit`.
struct FittedRailroad: View {
    let diagram: RailroadDiagram
    let ebnf: String
    let limit: CGFloat
    var onRule: ((String) -> Void)?

    var body: some View {
        FitDiagram(natural: diagram.size, readable: RailroadView.readable, upTo: limit) { zoom in
            RailroadView(diagram: diagram, ebnf: ebnf, zoom: zoom, onRule: onRule)
        }
        .frame(maxWidth: diagram.size.width * max(limit, RailroadView.readable))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// An exercise's grammar, as diagrams or as text. Each rule wraps at its column's width, and the
/// rules sit side by side when there's room.
struct GrammarPanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let grammar: String
    /// How far to magnify the diagrams, over the text size.
    var limit: CGFloat = 1
    @AppStorage("grammarView") private var mode = "diagram"
    @State private var highlighted: String?
    @State private var width: CGFloat = 300

    private static let inset: CGFloat = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $mode) {
                Text(app.t("Diagrams", "Diagramas")).tag("diagram")
                Text("EBNF").tag("ebnf")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()

            if mode == "ebnf" {
                CodeBlock(code: grammar, language: .ebnf)
            } else {
                diagrams
            }
        }
    }

    @ViewBuilder private var diagrams: some View {
        switch Result(catching: { try EBNF.parse(grammar, language: app.language) }) {
        case .success(let rules):
            let base = min(scale, 1.5)
            let grid = CardGrid(minimum: 290 * base)
            let cell = grid.columnWidth(in: width) - 2 * Self.inset
            // Shrinking a little comes before wrapping into more lines.
            let smallest = 0.88 * base
            let drawn = rules.map { (name: $0.name, ebnf: "\($0.name) = \($0.expr.ebnf)", diagram: Railroad.diagram(for: $0.expr, maxWidth: cell / smallest)) }
            // A single magnification for all rules: the one the widest accepts.
            let zoom = max(smallest, min(limit * base, cell / (drawn.map(\.diagram.size.width).max() ?? cell)))
            ScrollViewReader { proxy in
                grid {
                    // By position: while typing, two rules can have the same name.
                    ForEach(Array(drawn.enumerated()), id: \.offset) { _, rule in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name)
                                .font(Theme.scaled(12 * limit, scale: scale, weight: .semibold, design: .monospaced))
                                .foregroundStyle(highlighted == rule.name ? Theme.text : TokenPalette.keyword)
                            FittedRailroad(diagram: rule.diagram, ebnf: rule.ebnf, limit: zoom) { target in
                                highlighted = target
                                if reduceMotion {
                                    proxy.scrollTo(target, anchor: .top)
                                } else {
                                    withAnimation { proxy.scrollTo(target, anchor: .top) }
                                }
                            }
                        }
                        .padding(Self.inset)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .background(highlighted == rule.name ? Theme.link.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                        .id(rule.name)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        case .failure:
            CodeBlock(code: grammar, language: .ebnf)
        }
    }
}
