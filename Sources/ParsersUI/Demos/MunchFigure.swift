import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// O lexer andando no autômato de onze estados: a cabeça de leitura vai o mais longe que der, e a marca guarda o
/// último ponto em que parar era seguro.
struct MunchFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var source = "12.x"
    @State var step = 0

    private static let maxLength = 16

    var body: some View {
        let text = String(source.prefix(Self.maxLength))
        let steps = MunchLexer.trace(text)
        let current = min(photographed ?? step, steps.count - 1)
        let now = steps[current]
        VStack(alignment: .leading, spacing: 16) {
            DemoInput(text: $source, presets: ["12.x", "x1<=12.5", "a===b", "1.2.3"], label: app.t("Lexer input", "Entrada do lexer"), keep: { String($0.prefix(Self.maxLength)) })
                .onChange(of: source) { step = 0 }
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: steps.count, message: message(now, Array(text)),
                kind: now.kind == .error ? .error : now.kind == .emit || now.kind == .end ? .accept : .other,
                reserving: steps.map { message($0, Array(text)) }
            )
            MunchTape(chars: Array(text), step: now)
                .motionSafeAnimation(.smooth(duration: 0.35), value: current)
            graph(now)
                .motionSafeAnimation(.smooth(duration: 0.35), value: current)
            VStack(alignment: .leading, spacing: 8) {
                PanelLabel(app.t("Tokens", "Tokens"))
                FlowLayout(spacing: 6) {
                    ForEach(now.tokens, id: \.self) { token in
                        TokenChip(text: String(Array(text)[token.range]), caption: "\(token.kind) \(token.range.lowerBound)–\(token.range.upperBound)", color: MunchTape.color(token.kind))
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 42 * scale, alignment: .topLeading)
            }
            .motionSafeAnimation(.smooth(duration: 0.3), value: now.tokens)
        }
    }

    /// Coluna e altura de cada estado; a coluna abre com a largura.
    private static let spots: [MunchLexer.State: (column: CGFloat, y: CGFloat)] = [
        .start: (0, 178), .integer: (1, 58), .point: (2, 58), .fraction: (3, 58), .name: (1, 120), .less: (1, 180), .lessEqual: (2, 180),
        .assign: (1, 240), .equal: (2, 240), .bang: (1, 300), .notEqual: (2, 300),
    ]

    private func graph(_ now: MunchLexer.Step) -> some View {
        let marked = now.kind == .begin || now.kind == .space || now.kind == .end ? nil : now.safeState
        let gap: CGFloat = room >= 560 ? 124 : 91
        return FitDiagram(natural: CGSize(width: 52 + gap * 3 + 29, height: 330), readable: 0.96, upTo: scale * 1.2) { zoom in
            AutomatonGraph(
                nodes: MunchLexer.State.allCases.map { GraphNode(id: $0.rawValue, center: CGPoint(x: 52 + gap * Self.spots[$0]!.column, y: Self.spots[$0]!.y), size: CGSize(width: 48, height: 48)) },
                edges: MunchLexer.edges.map { edge in
                    GraphEdge(
                        from: edge.from.rawValue, to: edge.to.rawValue, label: edge.label, bend: edge.from == .start ? 5 : 0,
                        loop: .degrees(edge.to == .name ? 0 : -90), labelAt: edge.from == .start ? 0.6 : edge.to == .fraction ? 0.4 : 0.5, color: TokenPalette.identifier,
                        look: edge == now.edge && now.kind == .advance ? .lit : .plain
                    )
                },
                zoom: zoom, active: now.kind == .end ? nil : now.state.rawValue, activeColor: now.kind == .error ? Theme.fail : Theme.link
            ) { node in
                let state = MunchLexer.State(rawValue: node.id)!
                StateDisc(
                    name: "\(node.id)", rule: state.token, final: state.token != nil, lit: state == marked || state == now.state && now.kind != .end,
                    tint: state == marked ? Theme.pass : now.kind == .error ? Theme.fail : Theme.link, zoom: zoom
                )
            }
        }
    }

    private func message(_ step: MunchLexer.Step, _ chars: [Character]) -> String {
        func read(_ i: Int) -> String { "<code>\(String(chars[i]).replacing("<", with: "&lt;"))</code>" }
        func piece(_ range: Range<Int>) -> String { "<code>\(String(chars[range]).replacing("<", with: "&lt;"))</code>" }
        switch step.kind {
        case .begin: return app.t("A token starts at position \(step.from), in state 0.", "Um token começa na posição \(step.from), no estado 0.")
        case .advance:
            return step.state.token.map { app.t(
                "Read \(read(step.head - 1)). State \(step.state.rawValue) accepts \($0): move the mark to position \(step.head).",
                "Leu \(read(step.head - 1)). O estado \(step.state.rawValue) aceita \($0): leva a marca para a posição \(step.head).")
            } ?? app.t(
                "Read \(read(step.head - 1)). State \(step.state.rawValue) accepts nothing: the mark stays where it was.",
                "Leu \(read(step.head - 1)). O estado \(step.state.rawValue) não aceita nada: a marca fica onde estava.")
        case .stuck:
            return step.head < chars.count
                ? app.t("From state \(step.state.rawValue) there’s no way out on \(chars[step.head] == " " ? app.t("a space", "espaço") : read(step.head)): stuck.", "Do estado \(step.state.rawValue) não há saída com \(chars[step.head] == " " ? "espaço" : read(step.head)): travou.")
                : app.t("The input is over: there’s nothing more to read.", "A entrada acabou: não há mais o que ler.")
        case .emit:
            let token = step.tokens.last!
            return app.t("Back to the mark, at position \(step.head). Out comes \(token.kind), with the text \(piece(token.range)).", "Volta à marca, na posição \(step.head). Sai \(token.kind), com o texto \(piece(token.range)).")
        case .space: return app.t("A space belongs to no token: skip it.", "Espaço não é de token nenhum: pula.")
        case .error: return app.t("No mark since position \(step.from): no rule accepts what starts there. Lexical error at position \(step.from).", "Nenhuma marca desde a posição \(step.from): regra nenhuma aceita o que começa ali. Erro léxico na posição \(step.from).")
        case .end: return app.t("End of the input: \(app.language.many(step.tokens.count, "token", "tokens", "token", "tokens")).", "Fim da entrada: \(app.language.many(step.tokens.count, "token", "tokens", "token", "tokens")).")
        }
    }
}

/// A entrada em casas, com a cabeça de leitura em cima e a marca do último final embaixo.
private struct MunchTape: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let chars: [Character]
    let step: MunchLexer.Step

    static func color(_ kind: String) -> Color {
        switch kind {
        case "NUM": TokenPalette.number
        case "ID": TokenPalette.identifier
        default: TokenPalette.op
        }
    }

    var body: some View {
        let side: CGFloat = 34, left: CGFloat = 26, top: CGFloat = 30
        FitDiagram(natural: CGSize(width: left * 2 + side * CGFloat(max(chars.count, 1)), height: 114), readable: 0.92, upTo: scale * 1.2) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(chars.indices, id: \.self) { i in
                    let token = step.tokens.first { $0.range.contains(i) }
                    let open = token == nil && i >= step.from && i < step.head
                    let color = token.map { Self.color($0.kind) } ?? (open ? Theme.link : Theme.edge)
                    VStack(spacing: 1 * zoom) {
                        Text(String(chars[i]))
                            .font(.system(size: 16 * zoom, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .frame(width: (side - 3) * zoom, height: (side - 3) * zoom)
                            .background(token != nil || open ? color.opacity(0.24) : Theme.node, in: RoundedRectangle(cornerRadius: 5 * zoom))
                            .overlay(RoundedRectangle(cornerRadius: 5 * zoom).strokeBorder(color, lineWidth: 1.3 * zoom))
                        Text("\(i)").font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(Theme.secondary)
                    }
                    .position(x: (left + side * (CGFloat(i) + 0.5)) * zoom, y: (top + side / 2 + 7) * zoom)
                }
                pointer(app.t("reading", "leitura"), "arrowtriangle.down.fill", Theme.link, zoom: zoom, textFirst: true)
                    .position(x: (left + side * CGFloat(step.head)) * zoom, y: 14 * zoom)
                pointer(app.t("mark", "marca"), "arrowtriangle.up.fill", Theme.pass, zoom: zoom, textFirst: false)
                    .opacity(step.safe == nil ? 0 : 1)
                    .position(x: (left + side * CGFloat(step.safe ?? step.from)) * zoom, y: (top + side + 31) * zoom)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Input \(String(chars)), reading at \(step.head)", "Entrada \(String(chars)), leitura na posição \(step.head)") + (step.safe.map { app.t(", mark at \($0)", ", marca na posição \($0)") } ?? ""))
    }

    private func pointer(_ title: String, _ symbol: String, _ color: Color, zoom: CGFloat, textFirst: Bool) -> some View {
        VStack(spacing: 1 * zoom) {
            if textFirst { Text(title) }
            Image(systemName: symbol).font(.system(size: 9 * zoom))
            if !textFirst { Text(title) }
        }
        .font(.system(size: 12 * zoom, weight: .semibold))
        .foregroundStyle(color)
        .fixedSize()
    }
}
