import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Uma célula por pergunta": as regras `expr` e `term` por posição da entrada. A linha que liga as
/// células abertas é a pilha de chamadas; a memória enche a célula, e sem ela a mesma célula roda de novo.
struct PackratMemoTable: View {
    typealias Cell = PackratTrace.Cell

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var depth = 2
    @State private var usesMemory = true
    @State private var step = 0
    @State private var picked: Cell?
    @State private var traces = BoundedCache<String, PackratTrace>(capacity: 12)

    var body: some View {
        let source = String(repeating: "(", count: depth) + "1" + String(repeating: ")", count: depth)
        let trace = traces.value(for: "\(source) \(usesMemory) \(app.language)") {
            PackratTrace(source, usesMemory: usesMemory, language: app.language)
        }
        VStack(alignment: .leading, spacing: 14) {
            controls
            TraceSteps(step: $step, messages: trace.steps.map(\.message), kind: { trace.steps[$0].kind == .done ? .accept : .other }) { step in
                VStack(alignment: .leading, spacing: 14) {
                    alternatives(trace.steps[step])
                    grid(trace, step: step)
                    summary(trace, step: step)
                }
            }
        }
        .onChange(of: depth) { restart() }
        .onChange(of: usesMemory) { restart() }
    }

    private func restart() {
        step = 0
        picked = nil
    }

    private var controls: some View {
        FlowLayout(spacing: 16, centered: true) {
            TracePicker(label: app.t("Memory", "Memória"), selection: $usesMemory, options: [
                (true, app.t("With memory", "Com memória")), (false, app.t("Without memory", "Sem memória")),
            ])
            HStack(spacing: 8) {
                Text(app.t("Parentheses", "Parênteses")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                Stepper(value: $depth, in: 0...4) {
                    Text("\(depth)").font(.system(size: 13 * scale, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                }
                .controlSize(.demo(scale))
                .accessibilityLabel(app.t("Levels of parentheses", "Níveis de parênteses"))
                .accessibilityValue("\(depth)")
            }
            .fixedSize()
        }
    }

    // MARK: - As alternativas de expr

    /// Em qual alternativa está o `expr` mais de dentro.
    private func alternatives(_ step: PackratTrace.Step) -> some View {
        let current = step.frames.last { $0.cell.rule == .expr }
        return FlowLayout(spacing: 6, centered: true) {
            Text("expr ←").foregroundStyle(TokenPalette.nonterminal)
            ForEach(Array(["term \"+\" expr", "term \"-\" expr", "term"].enumerated()), id: \.offset) { i, text in
                HStack(spacing: 6) {
                    if i > 0 { Text("/").foregroundStyle(Theme.secondary) }
                    let isCurrent = current?.alternative == i
                    let failed = (current?.alternative ?? 0) > i
                    Text(text)
                        .strikethrough(failed)
                        .foregroundStyle(failed ? Theme.secondary : Theme.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isCurrent ? Theme.link.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(isCurrent ? Theme.link : Theme.hairline))
                }
            }
            if let current {
                Text(app.t("in the call from \(current.cell.position)", "na chamada a partir de \(current.cell.position)"))
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .font(.system(size: 12 * scale, design: .monospaced))
        .accessibilityElement(children: .combine)
    }

    // MARK: - A tabela

    private func grid(_ trace: PackratTrace, step: Int) -> some View {
        let columns = trace.tokens.count + 1
        let label = 46 * scale
        return FillWidth(least: label + CGFloat(columns) * 48 * scale, limit: label + CGFloat(columns) * 84 * scale) { width in
            let gap = 8 * scale
            let side = (width - label) / CGFloat(columns)
            let height = 50 * scale
            let head = 50 * scale
            let center = { (cell: Cell) in
                CGPoint(
                    x: label + (CGFloat(cell.position) + 0.5) * side,
                    y: head + (CGFloat(PackratTrace.Rule.allCases.firstIndex(of: cell.rule) ?? 0) + 0.5) * (height + gap)
                )
            }
            let current = trace.steps[step]
            let runs = trace.runs(through: step)
            let answered = trace.answered(through: step)
            ZStack(alignment: .topLeading) {
                ForEach(0..<columns, id: \.self) { i in
                    header(trace, i).frame(width: side, height: head).position(x: label + (CGFloat(i) + 0.5) * side, y: head / 2)
                }
                ForEach(PackratTrace.Rule.allCases, id: \.self) { rule in
                    Text(rule.rawValue)
                        .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TokenPalette.nonterminal)
                        .fixedSize()
                        .frame(width: label, alignment: .leading)
                        .position(x: label / 2, y: center(Cell(rule, 0)).y)
                }
                Path { p in p.addLines(current.frames.map { center($0.cell) }) }
                    .stroke(Theme.link, style: StrokeStyle(lineWidth: 2.5 * scale, lineCap: .round, lineJoin: .round))
                    .accessibilityHidden(true)
                ForEach(PackratTrace.Rule.allCases, id: \.self) { rule in
                    ForEach(0..<columns, id: \.self) { position in
                        let cell = Cell(rule, position)
                        MemoCell(
                            cell: cell, look: look(cell, current, answered), runs: runs[cell] ?? 0,
                            answer: answered.contains(cell) && usesMemory ? trace.answers[cell] : nil, isPicked: picked == cell
                        ) { picked = picked == cell ? nil : cell }
                            .frame(width: side - gap, height: height)
                            .position(center(cell))
                    }
                }
            }
            .frame(width: width, height: head + 2 * (height + gap), alignment: .topLeading)
        }
    }

    private func header(_ trace: PackratTrace, _ i: Int) -> some View {
        VStack(spacing: 2) {
            if i < trace.tokens.count {
                Text(trace.tokens[i])
                    .font(.system(size: 15 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(trace.tokens[i] == "1" ? TokenPalette.number : TokenPalette.punctuation)
            } else {
                Text(app.t("end", "fim")).font(.system(size: 11 * scale)).foregroundStyle(Theme.secondary)
            }
            Text("\(i)").font(.system(size: 10 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .padding(.bottom, 6 * scale)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func look(_ cell: Cell, _ step: PackratTrace.Step, _ answered: Set<Cell>) -> MemoCell.Look {
        if step.cell == cell {
            switch step.kind {
            case .recall: return .recalled
            case .run: return .running
            case .store where usesMemory: return .stored
            default: break
            }
        }
        if step.frames.contains(where: { $0.cell == cell }) { return .open }
        return answered.contains(cell) && usesMemory ? .stored : .idle
    }

    // MARK: - Contadores e quem perguntou

    @ViewBuilder
    private func summary(_ trace: PackratTrace, step: Int) -> some View {
        FlowLayout(spacing: 28) {
            TraceCounter(app.t("rule bodies run", "corpos de regra rodados"), one: app.t("rule body run", "corpo de regra rodado"), trace.steps[step].bodies, color: PackratDemo.naiveColor)
            if usesMemory {
                TraceCounter(app.t("answers from memory", "respostas da memória"), one: app.t("answer from memory", "resposta da memória"), trace.steps[step].recalls, color: PackratDemo.memoColor)
            } else {
                TraceCounter(app.t("different questions", "perguntas diferentes"), one: app.t("question so far", "pergunta até aqui"), trace.runs(through: step).count)
            }
            TraceCounter(app.t("bodies when it ends", "corpos no fim"), trace.bodyCount, color: Theme.secondary)
        }
        Text(whoAsked(trace, step: step))
            .font(.system(size: 12 * scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: (room < 560 ? 32 : 16) * scale, alignment: .topLeading)
    }

    private func whoAsked(_ trace: PackratTrace, step: Int) -> String {
        guard let picked else {
            return app.t("Click a cell to see who asked its question.", "Clique numa célula para ver quem fez a pergunta dela.")
        }
        let name = app.t("\(picked.rule.rawValue) from \(picked.position)", "\(picked.rule.rawValue) a partir de \(picked.position)")
        let callers = trace.callers(of: picked, through: step)
        guard !callers.isEmpty else { return app.t("Nobody has asked for \(name) yet.", "Ninguém perguntou por \(name) ainda.") }
        let who = callers.map { caller, count in
            let times = app.t(count == 1 ? "once" : "\(count) times", count == 1 ? "1 vez" : "\(count) vezes")
            guard let caller else { return app.t("the parse itself, \(times)", "o começo da análise, \(times)") }
            return app.t("\(caller.rule.rawValue) from \(caller.position), \(times)", "\(caller.rule.rawValue) a partir de \(caller.position), \(times)")
        }
        return app.t("Who asked for \(name): ", "Quem perguntou por \(name): ") + who.joined(separator: "; ") + "."
    }
}

private struct MemoCell: View {
    enum Look { case idle, open, running, stored, recalled }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let cell: PackratTrace.Cell
    let look: Look
    let runs: Int
    /// nil enquanto não há resposta guardada; dentro, nil quando a resposta é que não casa.
    let answer: Int??
    let isPicked: Bool
    let pick: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        Button(action: pick) {
            VStack(spacing: 0) {
                if let answer {
                    Text(answer == nil ? app.t("no", "não") : app.t("up to", "até"))
                        .font(.system(size: 10 * scale))
                        .foregroundStyle(Theme.secondary)
                    Text(answer.map(String.init) ?? app.t("match", "casa"))
                        .font(.system(size: 15 * scale, weight: .bold, design: .monospaced))
                        .foregroundStyle(PackratDemo.memoColor)
                } else if runs > 0 {
                    Text(app.t("ran", "rodou"))
                        .font(.system(size: 10 * scale))
                        .foregroundStyle(Theme.secondary)
                    Text("\(runs)×")
                        .font(.system(size: 14 * scale, weight: .bold, design: .monospaced))
                        .foregroundStyle(PackratDemo.naiveColor)
                        .contentTransition(.numericText())
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: shape)
            .background(Theme.node, in: shape)
            .overlay(shape.strokeBorder(border, style: StrokeStyle(lineWidth: look == .idle ? 1 : 2, dash: look == .idle && runs == 0 ? [3, 3] : [])))
            .overlay { if isPicked { shape.strokeBorder(Theme.text, lineWidth: 1.5).padding(-3) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(app.t("\(cell.rule.rawValue) from \(cell.position)", "\(cell.rule.rawValue) a partir de \(cell.position)"))
        .accessibilityValue(spoken)
    }

    private var fill: Color {
        switch look {
        case .running: PackratDemo.naiveColor.opacity(0.34)
        case .recalled: PackratDemo.memoColor.opacity(0.42)
        case .stored: PackratDemo.memoColor.opacity(0.13)
        case .open: Theme.link.opacity(0.08)
        case .idle: runs > 0 ? PackratDemo.naiveColor.opacity(0.1) : .clear
        }
    }

    private var border: Color {
        switch look {
        case .running: PackratDemo.naiveColor
        case .recalled, .stored: PackratDemo.memoColor
        case .open: Theme.link
        case .idle: Theme.edge
        }
    }

    private var spoken: String {
        let state = switch look {
        case .idle: runs == 0 ? app.t("not asked", "não perguntada") : app.t("finished", "terminada")
        case .open: app.t("waiting", "esperando")
        case .running: app.t("running", "rodando")
        case .stored: app.t("answer kept", "resposta guardada")
        case .recalled: app.t("answered from memory", "respondida pela memória")
        }
        return state + app.t(", ran ", ", rodou ") + app.language.many(runs, "time", "times", "vez", "vezes")
    }
}
