import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Cada caixa é uma função": as chamadas dos combinadores do capítulo, uma embaixo da outra. A
/// largura de uma caixa é a das chamadas que ela fez, e o valor aparece nela quando a função volta.
struct CombinatorRunDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = "1+2*3"
    @State private var numberFirst = true
    @State private var usesLazy = true
    @State private var step = 0
    @State private var focus: Int?
    @State private var traces = BoundedCache<String, CombinatorTrace>(capacity: 12)

    private static let maxLength = 9

    var body: some View {
        let trace = traces.value(for: "\(source) \(numberFirst) \(app.language)") {
            CombinatorTrace(source, numberFirst: numberFirst, language: app.language)
        }
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(
                text: $source, presets: ["1+2", "1+2*3", "(1+2)*3", "1+"],
                keep: { String($0.prefix(Self.maxLength)) }
            )
            options
            if usesLazy {
                TraceSteps(step: $step, messages: trace.steps.map(\.message), kind: { kind(trace, $0) }) { step in
                    VStack(alignment: .leading, spacing: 12) {
                        tape(trace, step)
                        path(trace)
                        CallTree(trace: trace, step: step, root: focus ?? 0) { focus = $0 == focus ? nil : $0 }
                        legend
                    }
                }
            } else {
                BrokenConstruction(numberFirst: numberFirst)
            }
        }
        .onChange(of: source) { restart() }
        .onChange(of: numberFirst) { restart() }
    }

    private func restart() {
        step = 0
        focus = nil
    }

    private func kind(_ trace: CombinatorTrace, _ step: Int) -> StepKind {
        guard trace.steps[step].kind == .done else { return .other }
        return trace.result?.end == trace.input.count ? .accept : .error
    }

    private var options: some View {
        let number = CombinatorTrace.Rule.number.name(for: app.language)
        return FlowLayout(spacing: 16, centered: true) {
            TracePicker(label: app.t("Order of choice", "Ordem do choice"), selection: $numberFirst, options: [
                (true, "choice(\(number), \"(\"…)"), (false, "choice(\"(\"…, \(number))"),
            ])
            Toggle(app.t("with lazy", "com lazy"), isOn: $usesLazy)
                .toggleStyle(.namedSwitch)
                .controlSize(.demo(scale))
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.text)
                .fixedSize()
        }
    }

    // MARK: - A entrada e o trecho da chamada

    private func tape(_ trace: CombinatorTrace, _ step: Int) -> some View {
        let call = trace.calls[trace.steps[step].call]
        let isBack = call.closed.map { $0 <= step } ?? false
        let end = isBack ? call.result?.end ?? call.position : call.position
        let side = 30 * scale
        let failed = isBack && call.result == nil
        let color = failed ? Theme.fail : isBack ? Theme.pass : Theme.link
        return HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    ForEach(0...trace.input.count, id: \.self) { i in
                        let isInside = i >= call.position && i < end
                        VStack(spacing: 1) {
                            Text(i < trace.input.count ? trace.input[i] == " " ? "␣" : trace.input[i] : app.t("end", "fim"))
                                .font(.system(size: (i < trace.input.count ? 15 : 10) * scale, weight: .semibold, design: i < trace.input.count ? .monospaced : .default))
                                .foregroundStyle(i < trace.input.count && trace.input[i] != " " ? Theme.text : Theme.secondary)
                                .frame(width: side, height: 26 * scale)
                                .background(isInside ? color.opacity(0.2) : .clear)
                            Text("\(i)").font(.system(size: 10 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                        }
                    }
                }
                Capsule()
                    .fill(color)
                    .frame(width: max(CGFloat(end - call.position) * side, 4), height: 4 * scale)
                    .offset(x: CGFloat(call.position) * side + (end == call.position ? side / 2 - 2 : 0))
            }
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Input \(trace.input.joined())", "Entrada \(trace.input.joined())"))
        .accessibilityValue(app.t("this call covers \(call.position) to \(end)", "esta chamada vai de \(call.position) a \(end)"))
    }

    // MARK: - O caminho até a caixa ampliada

    private func path(_ trace: CombinatorTrace) -> some View {
        var ids: [Int] = []
        var next = focus
        while let id = next {
            if !CallTree.isMerged(trace, id) { ids.append(id) }
            next = trace.calls[id].parent
        }
        return FlowLayout(spacing: 4, centered: true) {
            if ids.isEmpty {
                Text(app.t("Click a box to see only its calls.", "Clique numa caixa para ver só as chamadas dela."))
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(Theme.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(ids.reversed(), id: \.self) { id in
                    Button(CallTree.name(trace.calls[id], app.language)) { focus = id == 0 ? nil : id }
                        .buttonStyle(ChipStyle(selected: id == focus))
                }
            }
        }
        .frame(minHeight: 24 * scale, alignment: .leading)
    }

    private var legend: some View {
        TraceLegend(entries: [
            (app.t("waiting for an answer", "esperando a resposta"), Theme.link, false),
            (app.t("returned a value", "devolveu um valor"), Theme.pass, false),
            (app.t("returned null", "devolveu null"), Theme.fail, true),
        ])
    }
}

/// As caixas. O `seq` de dentro de um `map` divide a caixa com ele: os dois fazem as mesmas chamadas.
private struct CallTree: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let trace: CombinatorTrace
    let step: Int
    let root: Int
    let pick: (Int) -> Void

    private struct Box: Identifiable {
        let id: Int
        let first: Int
        let last: Int
        let row: Int
    }

    static func isMerged(_ trace: CombinatorTrace, _ id: Int) -> Bool {
        guard let parent = trace.calls[id].parent else { return false }
        return trace.calls[id].label == "seq" && trace.calls[parent].label == "map"
    }

    static func name(_ call: CombinatorTrace.Call, _ language: AppLanguage) -> String {
        call.rule?.name(for: language) ?? call.label
    }

    var body: some View {
        let boxes = layout()
        let columns = (boxes.map(\.last).max() ?? 0) + 1
        let rows = (boxes.map(\.row).max() ?? 0) + 1
        FillWidth(least: CGFloat(columns) * 46 * scale, limit: CGFloat(columns) * 120 * scale) { width in
            drawing(boxes, side: width / CGFloat(columns), rows: rows)
        }
    }

    private func drawing(_ boxes: [Box], side: CGFloat, rows: Int) -> some View {
        let height = 40 * scale
        return ZStack(alignment: .topLeading) {
            ForEach(boxes) { box in
                let call = trace.calls[box.id]
                if call.opened <= step {
                    button(call)
                        .frame(width: CGFloat(box.last - box.first + 1) * side - 3, height: height - 3)
                        .offset(x: CGFloat(box.first) * side, y: CGFloat(box.row) * height)
                        .transition(.opacity.combined(with: .offset(y: -8)))
                }
            }
        }
        .frame(width: side * CGFloat((boxes.map(\.last).max() ?? 0) + 1), height: height * CGFloat(rows), alignment: .topLeading)
        .padding(.bottom, 2)
    }

    private func layout() -> [Box] {
        var boxes: [Box] = []
        var leaf = 0
        func visit(_ id: Int, row: Int) {
            let merged = Self.isMerged(trace, id)
            let first = leaf
            let slot = boxes.count
            if !merged { boxes.append(Box(id: id, first: first, last: first, row: row)) }
            let children = trace.calls[id].children
            for child in children { visit(child, row: merged ? row : row + 1) }
            if children.isEmpty { leaf += 1 }
            if !merged { boxes[slot] = Box(id: id, first: first, last: leaf - 1, row: row) }
        }
        visit(root, row: 0)
        return boxes
    }

    /// O valor que a caixa mostra: o do `map`, ou o do `seq` de dentro enquanto o `map` não rodou.
    private func answer(_ call: CombinatorTrace.Call) -> CombinatorTrace.Call.Result?? {
        if let closed = call.closed, closed <= step { return .some(call.result) }
        guard call.label == "map", let inner = call.children.first, let closed = trace.calls[inner].closed, closed <= step else { return nil }
        return .some(trace.calls[inner].result)
    }

    private func button(_ call: CombinatorTrace.Call) -> some View {
        let answer = answer(call)
        let isCurrent = trace.steps[step].call == call.id || call.children.contains { $0 == trace.steps[step].call && Self.isMerged(trace, $0) }
        let color = answer == nil ? Theme.link : answer! == nil ? Theme.fail : Theme.pass
        let failed = answer.map { $0 == nil } ?? false
        let shape = RoundedRectangle(cornerRadius: 5 * scale, style: .continuous)
        let value = answer.map { $0?.value.description ?? "null" }
        return Button { pick(call.id) } label: {
            VStack(spacing: 0) {
                Text(Self.name(call, app.language))
                    .font(.system(size: 11 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(call.rule != nil ? TokenPalette.nonterminal : call.isLeaf ? TokenPalette.string : TokenPalette.keyword)
                Text(value ?? "…")
                    .font(.system(size: 10.5 * scale, design: .monospaced))
                    .foregroundStyle(answer == nil ? Theme.secondary : color)
                    .contentTransition(.opacity)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.91)
            .padding(.horizontal, 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color.opacity(isCurrent ? 0.3 : 0.09), in: shape)
            .overlay(shape.strokeBorder(color.opacity(isCurrent ? 1 : 0.55), style: StrokeStyle(lineWidth: isCurrent ? 2 : 1, dash: failed ? [3, 2] : [])))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(value ?? app.t("waiting", "esperando"))
        .accessibilityLabel(app.t("\(Self.name(call, app.language)) at \(call.position)", "\(Self.name(call, app.language)) em \(call.position)"))
        .accessibilityValue(value ?? app.t("waiting", "esperando"))
    }
}

/// Sem o `lazy`: a construção das três regras para na primeira, antes de existir texto para ler.
private struct BrokenConstruction: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    let numberFirst: Bool

    private enum Piece: Hashable { case use, definition }

    var body: some View {
        let factor = CombinatorTrace.Rule.factor.name(for: app.language)
        let term = CombinatorTrace.Rule.term.name(for: app.language)
        let number = CombinatorTrace.Rule.number.name(for: app.language)
        VStack(alignment: .leading, spacing: 10) {
            row(failed: true, app.t("ReferenceError: expr has no value yet", "ReferenceError: expr ainda não tem valor")) {
                code("const \(factor) = choice(\(numberFirst ? "\(number), " : "")seq(token(\"(\"), ")
                code("expr").padding(.horizontal, 3).background(Theme.fail.opacity(0.25), in: RoundedRectangle(cornerRadius: 3)).pieceFrame(Piece.use)
                code(", token(\")\"))\(numberFirst ? "" : ", \(number)"));")
            }
            row(failed: false, app.t("never runs", "não chega a rodar")) { code("const \(term) = map(seq(\(factor), …), …);") }
            row(failed: false, app.t("never runs", "não chega a rodar")) {
                code("const ")
                code("expr").padding(.horizontal, 3).background(Theme.link.opacity(0.25), in: RoundedRectangle(cornerRadius: 3)).pieceFrame(Piece.definition)
                code(" = map(seq(\(term), …), …);")
            }
            Text(app.t(
                "The program stops while building the grammar, with no text read. With lazy(() => expr), the name is only looked up when the parser runs, and by then all three lines have run.",
                "O programa para ao montar a gramática, sem ter lido texto nenhum. Com lazy(() => expr), o nome só é procurado quando o parser roda, e a essa altura as três linhas já rodaram."
            ))
            .font(.system(size: 13 * scale))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
        }
        .overlayPreferenceValue(PieceFrames.self) { frames in
            GeometryReader { proxy in
                if let use = frames[AnyHashable(Piece.use)], let definition = frames[AnyHashable(Piece.definition)] {
                    let from = proxy[use], to = proxy[definition]
                    // Pela margem e pelos vãos entre as caixas, para não riscar o código nem o erro.
                    DetourArrow(from: CGPoint(x: from.midX, y: from.maxY + 1), lane: from.maxY + 7, margin: proxy.size.width - 5, back: to.minY - 15, to: CGPoint(x: to.midX, y: to.minY - 1))
                        .stroke(Theme.fail, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [4, 3]))
                        .accessibilityHidden(true)
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func row(failed: Bool, _ note: String, @ViewBuilder _ line: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: failed ? 13 : 4) {
            FlowLayout(spacing: 0, centered: true) { line() }
            HStack(spacing: 5) {
                Image(systemName: failed ? "xmark.circle.fill" : "minus.circle").accessibilityHidden(true)
                Text(note)
            }
            .font(.system(size: 11 * scale, weight: failed ? .semibold : .regular))
            .foregroundStyle(failed ? Theme.fail : Theme.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .inset()
        .opacity(failed ? 1 : 0.8)
        .accessibilityElement(children: .combine)
    }

    private func code(_ text: String) -> some View {
        Text(text).font(.system(size: 12 * scale, design: .monospaced)).foregroundStyle(Theme.text).lineLimit(1).fixedSize()
    }
}

/// Desce até `lane`, vai à margem, desce até `back` e volta por cima do alvo.
private struct DetourArrow: Shape {
    let from: CGPoint
    let lane: CGFloat
    let margin: CGFloat
    let back: CGFloat
    let to: CGPoint

    func path(in rect: CGRect) -> Path {
        let corners = [CGPoint(x: from.x, y: lane), CGPoint(x: margin, y: lane), CGPoint(x: margin, y: back), CGPoint(x: to.x, y: back), to]
        return Path { p in
            p.move(to: from)
            for (corner, next) in zip(corners, corners.dropFirst()) {
                p.addArc(tangent1End: corner, tangent2End: next, radius: 5)
            }
            p.addLine(to: to)
            p.move(to: CGPoint(x: to.x - 4, y: to.y - 5))
            p.addLine(to: to)
            p.addLine(to: CGPoint(x: to.x + 4, y: to.y - 5))
        }
    }
}
