import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Descida recursiva, passo a passo": as três funções, a pilha de chamadas e as árvores que
/// nascem na volta de cada chamada.
struct RecursiveDescentDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var source = "1 + 2 * 3"
    @State private var step = 0
    /// O tamanho da maior floresta do rastro de cada entrada, medido uma vez.
    @State private var forests = BoundedCache<String, CGSize>(capacity: 8)

    // O rastro de cada entrada fica no cache do motor: um passo do reprodutor só redesenha.
    var body: some View {
        let outcome = InputLimit.stepByStep.run(source, language: app.language) { try app.engine.recursiveDescent($0) }
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "8 - 3 - 2", "1 + * 2"], label: app.t("Recursive descent parser input", "Entrada do parser de descida recursiva"))
            switch outcome {
            case .success(let trace): steps(trace, forest: forests.value(for: source) { TreeView.size(of: trace.steps.map(\.roots)) })
            case .failure(let error): DemoFailure(message: error.message)
            }
        }
        .onChange(of: source) { step = 0 }
    }

    @ViewBuilder
    private func steps(_ trace: StepTrace<RecursiveDescentStep>, forest: CGSize) -> some View {
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        if let current {
            StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
            // Empilhado, o que muda a cada passo fica perto dos botões, e o código vai para baixo.
            Columns(split: .leading(440 * scale), stacked: room < 680, trailingFirst: true) {
                DemoPanel {
                    PanelLabel(app.t("The three functions", "As três funções"))
                    ForEach(["expr", "term", "factor"], id: \.self) { fn in
                        let on = current.stack.last == fn
                        CodeBlock(snippet: CodeSnippet(segments: app.guide.rdCode[fn] ?? []), size: 10.5)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.link : .clear, lineWidth: 1.5))
                            .opacity(on ? 1 : 0.5)
                    }
                }
                DemoPanel {
                    PanelLabel("Tokens", note: app.t("the ring marks the next one", "o anel marca o próximo"))
                    TokenStrip(tokens: trace.tokens, position: current.pos, finished: current.type == .accept)
                    PanelLabel(app.t("Call stack", "Pilha de chamadas"), note: app.t("top at the top", "topo em cima"))
                    CallStackView(frames: current.stack, rows: trace.steps.map(\.stack.count).max() ?? 0)
                    PanelLabel(app.t("Trees built so far", "Árvores já montadas"))
                    TreeView(
                        roots: current.roots,
                        fresh: Set([current.fresh?.id].compactMap { $0 }),
                        name: app.t("Trees built so far", "Árvores já montadas"),
                        empty: app.t("no nodes yet: the tree only grows as calls return", "nenhum nó ainda: a árvore só nasce na volta das chamadas"),
                        reserving: forest
                    )
                }
            }
            .motionSafeAnimation(.easeOut(duration: 0.15), value: step)
        }
    }
}

/// Pilha de chamadas vertical: o topo em cima, destacado.
struct CallStackView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let frames: [String]
    /// Quantas chamadas a pilha chega a ter: o lugar delas fica reservado (até oito).
    var rows = 4

    var body: some View {
        VStack(spacing: 4) {
            if frames.isEmpty {
                Text(app.t("empty stack", "pilha vazia"))
                    .font(.system(size: 12 * scale, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            ForEach(Array(frames.enumerated().reversed()), id: \.offset) { i, frame in
                let top = i == frames.count - 1
                HStack {
                    Text(frame.contains("(") ? frame : frame + "()").fontWeight(.semibold)
                    Spacer()
                    Text(app.t("level \(i + 1)", "nível \(i + 1)")).font(.system(size: 10 * scale)).foregroundStyle(Theme.secondary)
                }
                .font(.system(size: 13 * scale, design: .monospaced))
                .foregroundStyle(top ? Theme.link : Theme.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(top ? Theme.link.opacity(0.1) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(top ? Theme.link : Theme.hairline))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CGFloat(min(rows, 8)) * (16 * scale + 14), alignment: .bottom)
        .padding(.bottom, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.edge).frame(height: 2) }
    }
}
