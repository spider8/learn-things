import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The Chomsky ladder: the learner drops a text into one of the four bands, nested one inside the
/// other, and that band's machine tries to recognize it.
struct LadderFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var sample = LanguageLadder.Sample.matched
    @State var band = LanguageLadder.Band.regular
    @State var n = 4
    @State private var step = 0
    @State private var hovered: LanguageLadder.Band?

    var body: some View {
        let steps = LanguageLadder.run(sample, in: band, n: n)
        let current = min(photographed ?? step, steps.count - 1)
        VStack(alignment: .leading, spacing: 16) {
            FlowLayout(spacing: 8, centered: true) {
                ForEach(LanguageLadder.Sample.allCases) { text in
                    Button { place(text, in: band) } label: { chip(text, strong: text == sample) }
                        .buttonStyle(.plain)
                        .draggable(text.rawValue)
                        .accessibilityLabel(app.t("Text \(title(text))", "Texto \(title(text))"))
                        .accessibilityAddTraits(text == sample ? .isSelected : [])
                }
                Stepper(value: $n, in: 1...6) { Text("n = \(n)").font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)) }
                    .controlSize(.demo(scale))
                    .fixedSize()
                    .accessibilityLabel("n")
                    .accessibilityValue("\(n)")
            }
            .frame(maxWidth: .infinity)
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: steps.count, message: steps[current].message(app.language),
                kind: steps[current].ending.map { $0 == .accepted ? .accept : .error } ?? .other, reserving: steps.map { $0.message(app.language) }
            )
            Columns(split: .fraction(0.5), stacked: room < 600) {
                bands(steps.last!.ending, done: current == steps.count - 1)
                DemoPanel {
                    PanelLabel(machine(band), note: LanguageLadder.Band(rawValue: max(band.rawValue, sample.band.rawValue)) == band ? nil : app.t("the extra memory sits idle", "a memória a mais fica parada"))
                    MachineView(sample: sample, band: LanguageLadder.Band(rawValue: max(band.rawValue, sample.band.rawValue))!, text: sample.text(n), step: steps[current], depth: steps.map(\.stack.count).max() ?? 0, room: room < 600 ? room - 24 : room / 2 - 34)
                }
            }
        }
        .onChange(of: sample) { step = 0 }
        .onChange(of: band) { step = 0 }
        .onChange(of: n) { step = 0 }
    }

    private func place(_ text: LanguageLadder.Sample, in target: LanguageLadder.Band) {
        withAnimation(.smooth(duration: 0.35)) { sample = text; band = target }
    }

    private func title(_ text: LanguageLadder.Sample) -> String {
        text == .halting ? app.t("does it halt?", "este programa para?") : String(text.text(n))
    }

    /// In the innermost band only about 14 characters fit next to its name.
    private func short(_ title: String) -> String { title.count <= 14 || sample == .halting ? title : title.prefix(12) + "…" }

    private func chip(_ text: LanguageLadder.Sample, strong: Bool) -> some View {
        SymbolChip(text: title(text), kind: "id", strong: strong)
    }

    private func machine(_ band: LanguageLadder.Band) -> String {
        switch band {
        case .regular: app.t("Finite automaton", "Autômato finito")
        case .contextFree: app.t("Automaton with a stack", "Autômato com pilha")
        case .contextSensitive: app.t("Tape the size of the input", "Fita do tamanho da entrada")
        case .unrestricted: app.t("Turing machine", "Máquina de Turing")
        }
    }

    private func name(_ band: LanguageLadder.Band) -> String {
        switch band {
        case .regular: app.t("type 3 · regular", "tipo 3 · regular")
        case .contextFree: app.t("type 2 · context-free", "tipo 2 · livre de contexto")
        case .contextSensitive: app.t("type 1 · context-sensitive", "tipo 1 · sensível ao contexto")
        case .unrestricted: app.t("type 0 · any rule", "tipo 0 · qualquer regra")
        }
    }

    /// One band inside the other, from the simplest, at the back, to the most general. The text
    /// stays in the band where it was dropped.
    private func bands(_ ending: LanguageLadder.Ending?, done: Bool) -> some View {
        let strip: CGFloat = 58 * min(scale, 1.4), order: [LanguageLadder.Band] = [.unrestricted, .contextSensitive, .contextFree, .regular]
        return ZStack(alignment: .bottom) {
            ForEach(Array(order.enumerated()), id: \.element) { i, place in
                let here = place == band
                let tint = here && done ? (ending == .accepted ? Theme.pass : Theme.fail) : Theme.link
                let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
                Button { self.place(sample, in: place) } label: {
                    HStack(spacing: 8) {
                        Text(name(place))
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .foregroundStyle(here ? Theme.text : Theme.secondary)
                        Spacer(minLength: 0)
                        if here { SymbolChip(text: short(title(sample)), kind: "id", strong: true) }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: strip)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(tint.opacity(here ? 0.2 : hovered == place ? 0.16 : 0.05), in: shape)
                    .overlay(shape.strokeBorder(here || hovered == place ? tint : Theme.edge, lineWidth: here ? 2.2 : 1.2))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .dropDestination(for: String.self) { dropped, _ in
                    guard let text = dropped.first.flatMap(LanguageLadder.Sample.init) else { return false }
                    self.place(text, in: place)
                    return true
                } isTargeted: { hovered = $0 ? place : hovered == place ? nil : hovered }
                .accessibilityLabel(app.t("Drop on \(name(place))", "Soltar em \(name(place))"))
                .accessibilityAddTraits(here ? .isSelected : [])
                .padding(.horizontal, CGFloat(i) * 9)
                .padding(.bottom, CGFloat(i) * 9)
                .frame(height: strip * CGFloat(4 - i) + 27)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The band's machine stopped at a step: the states, the stack or the tape.
private struct MachineView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let sample: LanguageLadder.Sample
    let band: LanguageLadder.Band
    let text: [Character]
    let step: LanguageLadder.Step
    /// The greatest height the stack reaches.
    let depth: Int
    let room: CGFloat

    var body: some View {
        VStack(spacing: 18) {
            tape
            switch band {
            case .regular: states
            case .contextFree: stack
            case .contextSensitive: EmptyView()
            case .unrestricted: memory
            }
        }
        .frame(maxWidth: .infinity, minHeight: 190 * min(scale, 1.4), alignment: .top)
        .motionSafeAnimation(.smooth(duration: 0.35), value: step)
    }

    /// The input in slots, with the read head. When very long, it wraps into lines.
    private var tape: some View {
        let side: CGFloat = 26, columns = min(text.count, max(Int(room / side), 6))
        let rows = (text.count + columns - 1) / columns
        let onTape = band == .contextSensitive
        let head = min(step.head, onTape ? text.count - 1 : text.count)
        return FitDiagram(natural: CGSize(width: side * CGFloat(columns) + 12, height: CGFloat(rows) * 44), readable: 0.85, upTo: scale * 1.25) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(text.indices, id: \.self) { i in
                    let crossed = step.crossed.contains(i), read = !onTape && i < step.head
                    let shape = RoundedRectangle(cornerRadius: 4 * zoom)
                    Text(String(text[i]))
                        .font(.system(size: 14 * zoom, weight: .semibold, design: .monospaced))
                        .foregroundStyle(crossed || read ? Theme.secondary : Theme.text)
                        .frame(width: (side - 3) * zoom, height: (side - 1) * zoom)
                        .background(crossed ? TokenPalette.op.opacity(0.2) : read ? Theme.fill : Theme.node, in: shape)
                        .overlay(shape.strokeBorder(crossed ? TokenPalette.op : Theme.edge, lineWidth: zoom))
                        .overlay {
                            if crossed {
                                Path { path in
                                    path.move(to: CGPoint(x: 3 * zoom, y: (side - 5) * zoom))
                                    path.addLine(to: CGPoint(x: (side - 7) * zoom, y: 4 * zoom))
                                }
                                .stroke(TokenPalette.op, style: StrokeStyle(lineWidth: 2 * zoom, lineCap: .round))
                            }
                        }
                        .position(x: (side * (CGFloat(i % columns) + 0.5) + 6) * zoom, y: (CGFloat(i / columns) * 44 + 27) * zoom)
                }
                if sample != .halting {
                    // Between two slots when it only reads; on top of one when it writes on the tape.
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 10 * zoom))
                        .foregroundStyle(step.ending == .lost ? Theme.fail : Theme.link)
                        .position(
                            x: (side * (CGFloat(head - head / columns * columns) + (onTape ? 0.5 : 0)) + (head > 0 && head % columns == 0 && !onTape ? side * CGFloat(columns) : 0) + 6) * zoom,
                            y: (CGFloat(head > 0 && head % columns == 0 && !onTape ? head / columns - 1 : head / columns) * 44 + 7) * zoom
                        )
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Input \(String(text)), at \(step.head)", "Entrada \(String(text)), na posição \(step.head)"))
    }

    private var states: some View {
        let phases = sample == .runs || sample == .halting
        let count = sample == .halting ? 1 : phases ? 3 : LanguageLadder.counters + 1
        let gap: CGFloat = 74
        let open = sample == .nested ? "(" : "a", close = sample == .nested ? ")" : "b"
        let edges: [GraphEdge] = sample == .halting
            ? [GraphEdge(from: 0, to: 0, label: "…")]
            : phases
            ? [GraphEdge(from: 0, to: 1, label: "a"), GraphEdge(from: 1, to: 1, label: "a"), GraphEdge(from: 1, to: 2, label: "b"), GraphEdge(from: 2, to: 2, label: "b")]
            : (0..<count - 1).flatMap { i in
                [GraphEdge(from: i, to: i + 1, label: sample == .copied ? "·" : open, bend: 13)]
                    + (sample == .copied ? [] : [GraphEdge(from: i + 1, to: i, label: close, bend: 13)])
            }
        return FitDiagram(natural: CGSize(width: 50 + gap * CGFloat(count - 1) + 34, height: 108), readable: 0.85, upTo: scale * 1.2) { zoom in
            AutomatonGraph(
                nodes: (0..<count).map { GraphNode(id: $0, center: CGPoint(x: 50 + gap * CGFloat($0), y: 62), size: CGSize(width: 38, height: 38)) },
                edges: edges.map { edge in
                    var edge = edge
                    edge.color = TokenPalette.identifier
                    return edge
                },
                zoom: zoom, active: min(step.state, count - 1), activeColor: step.ending == .lost ? Theme.fail : Theme.link
            ) { node in
                StateDisc(name: "\(node.id)", final: node.id == sample.accepting, lit: node.id == step.state, tint: step.ending == .lost ? Theme.fail : Theme.link, zoom: zoom)
            }
        }
    }

    private var stack: some View {
        let height = 21 * min(scale, 1.4)
        return VStack(spacing: 3) {
            Spacer(minLength: 0)
            ForEach(Array(step.stack.enumerated().reversed()), id: \.offset) { i, char in
                Text(String(char))
                    .font(.system(size: 13 * min(scale, 1.4), weight: .semibold, design: .monospaced))
                    .foregroundStyle(TokenPalette.identifier)
                    .frame(width: 72 * min(scale, 1.4), height: height)
                    .background(TokenPalette.identifier.opacity(i == step.stack.count - 1 ? 0.3 : 0.12), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(TokenPalette.identifier.opacity(0.6)))
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            Rectangle().fill(step.ending == .lost ? Theme.fail : Theme.figureLine).frame(width: 92 * min(scale, 1.4), height: 2)
            LabelText(app.t("stack", "pilha")).padding(.top, 4)
        }
        .frame(height: (height + 3) * CGFloat(depth) + 26, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Stack with \(step.stack.count)", "Pilha com \(step.stack.count)"))
    }

    private var memory: some View {
        HStack(spacing: 22) {
            VStack(spacing: 4) {
                Text("\(step.state)").font(Theme.scaled(26, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).contentTransition(.numericText())
                LabelText(app.t("n on the tape", "n na fita"))
            }
            VStack(spacing: 4) {
                Text("\(step.head)").font(Theme.scaled(26, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).contentTransition(.numericText())
                LabelText(app.t("rounds", "voltas"))
            }
        }
        .foregroundStyle(step.ending == .endless ? Theme.fail : Theme.text)
        .padding(.top, 20)
    }
}
