import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Roda `parse` numa entrada livre e mostra as chamadas de cada regra em faixas, sobre a
/// entrada, com um passo a passo.
struct TryItView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    @Binding var focusLine: Int?
    @State private var step = 0
    @State private var selected: Int?
    @State private var showEmpty = false
    @State private var playing = false

    var body: some View {
        VStack(spacing: 0) {
            inputBar
            Divider().overlay(Theme.hairline)
            if let trace = session.trace {
                content(trace)
            } else {
                Text(app.t(
                    "Type an input and press Return to see every rule your parser calls.",
                    "Escreva uma entrada e aperte Enter para ver cada regra que o seu parser chama."
                ))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: session.trace) { _, trace in
            step = trace.map { CallTree(events: $0.events, names: $0.ruleNames).stepCount } ?? 0
            selected = nil
        }
        .onChange(of: selected) { _, id in
            guard let trace = session.trace, let id else { focusLine = nil; return }
            let tree = CallTree(events: trace.events, names: trace.ruleNames)
            focusLine = tree.nodes.indices.contains(id) && tree.nodes[id].callLine > 0 ? tree.nodes[id].callLine : nil
        }
        .onDisappear { focusLine = nil }
    }

    private var inputBar: some View {
        HStack(alignment: .top, spacing: 8) {
            // Cresce com as linhas da entrada: Enter roda, ⌥Enter quebra a linha.
            TextField(app.t("Input", "Entrada"), text: Binding(get: { session.tryInput }, set: { session.tryInput = $0 }), axis: .vertical)
                .lineLimit(1...5)
                .font(.system(size: 13, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .onSubmit { session.runTrace() }
                .accessibilityLabel(app.t("Input", "Entrada"))
                .help(app.t("Return runs it; ⌥Return adds a line", "Enter roda; ⌥Enter quebra a linha"))
            Button { session.runTrace() } label: { Label(app.t("Try it", "Experimentar"), systemImage: "play") }
                .disabled(session.tracing)
            Menu(app.t("Examples", "Exemplos")) {
                Button(visibleInput(session.exercise.sample, language: app.language)) { session.runTrace(input: session.exercise.sample) }
                Divider()
                ForEach(Array(session.exercise.tests.prefix(14).enumerated()), id: \.offset) { _, t in
                    Button(visibleInput(t.input, language: app.language)) { session.runTrace(input: t.input) }
                }
            }
            .fixedSize()
        }
        .padding(10)
    }

    @ViewBuilder private func content(_ trace: TraceResult) -> some View {
        let tree = CallTree(events: trace.events, names: trace.ruleNames)
        VStack(alignment: .leading, spacing: 0) {
            ResultLine(trace: trace, input: session.traceInput)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            if tree.stepCount > 0 {
                StepControls(step: $step, playing: $playing, count: tree.stepCount, showEmpty: $showEmpty)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                HSplitView {
                    LaneView(tree: tree, input: session.traceInput, marks: trace.marks, step: step,
                             showEmpty: showEmpty, selected: $selected)
                        .frame(minWidth: 320)
                    CallInfo(tree: tree, step: step, selected: selected)
                        .frame(minWidth: 220, idealWidth: 260, maxWidth: 340)
                }
            } else if trace.compileError == nil {
                Text(app.t(
                    "No rules traced. Functions declared at the top level (column 0) appear here.",
                    "Nenhuma regra rastreada. Funções declaradas no topo do código (na coluna 0) aparecem aqui."
                ))
                    .font(.system(size: 12)).foregroundStyle(Theme.secondary).padding(14)
            }
            Spacer(minLength: 0)
        }
        .task(id: playing) {
            guard playing else { return }
            if step >= tree.stepCount { step = 0 }
            while playing, step < tree.stepCount, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(140))
                step += 1
            }
            playing = false
        }
    }
}

private struct ResultLine: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let trace: TraceResult
    let input: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let c = trace.compileError {
                Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.fail).accessibilityLabel(app.t("Error", "Erro"))
                Text(c.message + (c.line.map { app.t(" (line \($0))", " (linha \($0))") } ?? "")).font(Theme.mono(scale)).foregroundStyle(Theme.fail)
            } else if trace.ok {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
                Text(app.t("parse returned", "parse devolveu")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                ValueText(text: trace.got ?? "undefined").lineLimit(3)
            } else if let e = trace.error, e.kind == "parse" {
                let pos = e.pos.map(String.init) ?? "?"
                MarkedInput(input: input, stopped: e.pos, message: app.t("ParseError at position \(pos): \(e.message)", "ParseError na posição \(pos): \(e.message)"))
            } else if let e = trace.error {
                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail).accessibilityLabel(app.t("Error", "Erro"))
                Text(e.message).font(.system(size: 12 * scale))
            }
            Spacer()
            if trace.truncated {
                Text(app.t("trace truncated (too many calls)", "rastro cortado (muitas chamadas)")).font(.system(size: 11 * scale)).foregroundStyle(Theme.warn)
            }
            Text(String(format: "%.2f ms", trace.milliseconds))
                .font(Theme.mono(scale))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
        }
        .textSelection(.enabled)
    }
}

private struct StepControls: View {
    @Environment(CourseModel.self) private var app
    @Binding var step: Int
    @Binding var playing: Bool
    let count: Int
    @Binding var showEmpty: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button { step = 0 } label: {
                Label(app.t("Start", "Início"), systemImage: "backward.end.fill").labelStyle(.iconOnly).clickTarget()
            }
            .accessibilityLabel(app.t("Start", "Início"))
            .help(app.t("Start", "Início"))

            Button { step = max(0, step - 1) } label: {
                Label(app.t("Previous step", "Passo anterior"), systemImage: "chevron.left").labelStyle(.iconOnly).clickTarget()
            }
            .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            .accessibilityLabel(app.t("Previous step", "Passo anterior"))
            .help(app.t("Previous step (⌥⌘←)", "Passo anterior (⌥⌘←)"))

            Button { playing.toggle() } label: {
                Label(playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"), systemImage: playing ? "pause.fill" : "play.fill")
                    .labelStyle(.iconOnly).clickTarget()
            }
            .accessibilityLabel(playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"))
            .help(playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"))

            Button { step = min(count, step + 1) } label: {
                Label(app.t("Next step", "Próximo passo"), systemImage: "chevron.right").labelStyle(.iconOnly).clickTarget()
            }
            .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            .accessibilityLabel(app.t("Next step", "Próximo passo"))
            .help(app.t("Next step (⌥⌘→)", "Próximo passo (⌥⌘→)"))

            Button { step = count } label: {
                Label(app.t("End", "Fim"), systemImage: "forward.end.fill").labelStyle(.iconOnly).clickTarget()
            }
            .accessibilityLabel(app.t("End", "Fim"))
            .help(app.t("End", "Fim"))

            Slider(value: Binding(get: { Double(step) }, set: { step = Int($0.rounded()) }), in: 0...Double(max(count, 1)))
                .accessibilityLabel(app.t("Step", "Passo"))
                .accessibilityValue(app.t("\(step) of \(count)", "\(step) de \(count)"))
            Text("\(step)/\(count)")
                .font(Theme.mono())
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .frame(width: 70, alignment: .trailing)
            Toggle(app.t("Empty", "Vazias"), isOn: $showEmpty).toggleStyle(.checkbox).font(.system(size: 11))
                .help(app.t("Show calls that consumed nothing", "Mostrar chamadas que não consumiram nada"))
        }
        .buttonStyle(.borderless)
        .controlSize(.small)
    }
}

/// A entrada no topo, uma célula por caractere; embaixo, uma caixa por chamada, do tamanho
/// do trecho que ela consumiu. Cresce até a largura do painel enquanto as faixas couberem na
/// altura. Para uma entrada longa caber, as células se apertam até 10 pt, com o texto inteiro; só
/// daí em diante rola.
private struct LaneView: View {
    let tree: CallTree
    let input: String
    let marks: [Int]
    let step: Int
    let showEmpty: Bool
    @Binding var selected: Int?

    var body: some View {
        let chars = Array(input)
        let lanes = tree.lanes(includeEmpty: showEmpty)
        let natural = CGSize(width: CGFloat(chars.count + 1) * 19 + 28, height: CGFloat(lanes.count + 1) * 24 + 32)
        GeometryReader { geo in
            drawing(chars, lanes: lanes, zoom: DiagramFit.zoom(natural: natural, in: geo.size, readable: 10 / 19))
        }
    }

    private func drawing(_ chars: [Character], lanes: [[Int]], zoom: CGFloat) -> some View {
        let cell = 19 * zoom
        let textZoom = max(zoom, 1)
        let rowHeight = 24 * textZoom
        let cursor = tree.cursor(at: step)
        let current = step > 0 && step <= tree.nodeAtStep.count ? tree.nodeAtStep[step - 1] : nil
        return ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    ForEach(Array(chars.enumerated()), id: \.offset) { i, ch in
                        Text(ch == " " ? "·" : ch == "\n" ? "↵" : String(ch))
                            .font(.system(size: max(14 * zoom, Theme.minimumSize), design: .monospaced))
                            .foregroundStyle(i < cursor ? Theme.text : Theme.tertiary)
                            .frame(width: cell, height: rowHeight)
                            .background(i < cursor ? Theme.link.opacity(0.16) : .clear)
                            .overlay(alignment: .bottom) {
                                if marks.contains(i) { Rectangle().fill(Theme.fail).frame(height: 2) }
                            }
                    }
                    Text("$").font(.system(size: max(12 * zoom, Theme.minimumSize), design: .monospaced)).foregroundStyle(Theme.tertiary).frame(width: cell, height: rowHeight)
                }
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(width: CGFloat(chars.count + 1) * cell, height: CGFloat(lanes.count) * rowHeight)
                    ForEach(Array(lanes.enumerated()), id: \.offset) { row, ids in
                        ForEach(ids, id: \.self) { id in
                            let n = tree.nodes[id]
                            if n.enterStep < step {
                                let boxWidth = max(cell * 0.9, CGFloat(n.end - n.start) * cell - 2)
                                Button { selected = (selected == id ? nil : id) } label: {
                                    CallBox(node: n, width: boxWidth, zoom: textZoom, finished: n.exitStep < step, current: current == id, selected: selected == id)
                                        .frame(width: boxWidth, height: rowHeight - 3 * textZoom)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(n.rule)(\(n.args))")
                                .accessibilityAddTraits(selected == id ? .isSelected : [])
                                .offset(x: CGFloat(n.start) * cell + 1, y: CGFloat(row) * rowHeight)
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .defaultScrollAnchor(.topLeading)
    }
}

private struct CallBox: View {
    let node: CallNode
    let width: CGFloat
    let zoom: CGFloat
    let finished: Bool
    let current: Bool
    let selected: Bool

    /// O nome cortado para a largura da caixa. Numa regra que consumiu um caractere só cabe a
    /// inicial, e ela diz mais que as reticências que o sistema poria no lugar do nome inteiro.
    private var label: String {
        let fits = max(1, Int((width - 6) / (6.1 * zoom)))
        if node.rule.count <= fits { return node.rule }
        return fits < 4 ? String(node.rule.prefix(fits)) : node.rule.prefix(fits - 1) + "…"
    }

    var body: some View {
        let color = node.threw && finished ? Theme.fail : TokenPalette.nonterminal
        Text(label)
            .font(.system(size: 10 * zoom, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(finished ? color : Theme.text)
            .background(color.opacity(finished ? 0.14 : 0.3), in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? Theme.text : current ? color : color.opacity(0.4), lineWidth: selected || current ? 1.5 : 1))
            .help(node.rule + "(" + node.args + ")")
            .contentShape(Rectangle())
    }
}

private struct CallInfo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let tree: CallTree
    let step: Int
    let selected: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let id = selected, tree.nodes.indices.contains(id) {
                    let n = tree.nodes[id]
                    LabelText(app.t("Call", "Chamada"), tracking: 1)
                    Text("\(n.rule)(\(n.args))").font(Theme.mono(scale)).foregroundStyle(TokenPalette.nonterminal)
                    info(
                        app.t("Span", "Trecho"),
                        app.t("positions \(n.start) to \(n.end)", "posições \(n.start) a \(n.end)")
                            + (n.isEmpty ? app.t(" (consumed nothing)", " (não consumiu nada)") : "")
                    )
                    if n.threw { info(app.t("Threw", "Lançou"), n.error ?? app.t("exception", "exceção"), color: Theme.fail) }
                    else if let r = n.result { info(app.t("Returned", "Devolveu"), r) }
                    if n.callLine > 0 { info(app.t("Called at line", "Chamada na linha"), "\(n.callLine)") }
                } else {
                    LabelText(app.t("Call stack", "Pilha de chamadas"), tracking: 1)
                    let stack = tree.stack(at: step)
                    if stack.isEmpty {
                        Text(step == 0
                            ? app.t("Nothing has run yet.", "Nada rodou ainda.")
                            : app.t("Empty stack: parse finished.", "Pilha vazia: parse terminou."))
                            .font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                    }
                    ForEach(stack.reversed(), id: \.self) { id in
                        let n = tree.nodes[id]
                        Text("\(n.rule)(\(n.args))").font(Theme.mono(scale)).foregroundStyle(Theme.text).lineLimit(1)
                    }
                    Text(app.t(
                        "Click a box to inspect the call. A narrow box only fits the start of the rule's name.",
                        "Clique numa caixa para ver a chamada. Numa caixa estreita só cabe o começo do nome da regra."
                    ))
                        .font(Theme.scaled(11, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(Theme.panel.opacity(0.4))
    }

    private func info(_ title: String, _ value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabelText(title, color: Theme.secondary)
            Text(value).font(Theme.mono(scale)).foregroundStyle(color).textSelection(.enabled)
        }
    }
}
