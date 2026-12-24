import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Desenha um diagrama de sintaxe, ampliado por `zoom`.
struct RailroadView: View {
    @Environment(CourseModel.self) private var app
    let diagram: RailroadDiagram
    /// O que o desenho diz, em EBNF, para o leitor de tela.
    let ebnf: String
    var zoom: CGFloat = 1
    var onRule: ((String) -> Void)?

    /// O texto do desenho tem 12 pt; nesta escala ele chega aos 10 pt, o menor do app.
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

/// Um diagrama do tamanho que a largura deixa, alinhado à esquerda e ampliado até `limit`.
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

/// A gramática de um exercício, como diagramas ou como texto. Cada regra quebra na largura da
/// coluna dela, e as regras ficam lado a lado quando há espaço.
struct GrammarPanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let grammar: String
    /// Até quanto ampliar os diagramas, sobre o tamanho do texto.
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
            // Encolher um pouco vem antes de quebrar em mais linhas.
            let smallest = 0.88 * base
            let drawn = rules.map { (name: $0.name, ebnf: "\($0.name) = \($0.expr.ebnf)", diagram: Railroad.diagram(for: $0.expr, maxWidth: cell / smallest)) }
            // Uma ampliação só para todas as regras: a que a mais larga aceita.
            let zoom = max(smallest, min(limit * base, cell / (drawn.map(\.diagram.size.width).max() ?? cell)))
            ScrollViewReader { proxy in
                grid {
                    // Pela posição: enquanto se escreve, duas regras podem ter o mesmo nome.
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
