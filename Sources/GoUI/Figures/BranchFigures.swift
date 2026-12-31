import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// The name hidden by another one like it, and the `switch` tested case by case.
enum BranchFigures: String, FigureGroup {
    case shadowing = "shadowing-scopes"
    case walk = "switch-walk"

    var body: some View {
        switch self {
        case .shadowing: ShadowingFigure()
        case .walk: SwitchWalkFigure()
        }
    }
}

// MARK: - Two identical names

private struct ShadowingFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var declares = true

    private struct Step {
        let line: Int
        let outer: Int
        var inner: Int?
        /// The `if` block is open.
        var open = false
        /// Where the name is read from: the inner block or outside it.
        var uses = true
        var changed = false
        /// How many lines are already out.
        var printed = 0
        let note: String
    }

    var body: some View {
        let program = Shadowing.program(declares: declares, lang), steps = declares ? shadowed : changed
        let output = program.output.components(separatedBy: "\n")
        VStack(spacing: 14) {
            SnippetChoice(selection: $declares, options: [(true, "total := 0"), (false, "total = 0")])
            FigureSteps(notes: steps.map(\.note)) { index in
                let step = steps[index]
                SketchStage(program: program.code, line: step.line, sketch: sketch(step), size: CGSize(width: 300, height: 164), spoken: step.note,
                            output: output.prefix(step.printed).joined(separator: "\n"), outputs: [program.output])
            }
            .id(declares)
        }
    }

    private var shadowed: [Step] {
        [
            Step(line: 1, outer: 10, changed: true, note: lang.t("The outer `total` is born, with 10.", "Nasce o `total` de fora, com 10.")),
            Step(line: 2, outer: 10, open: true, note: lang.t("The condition reads the only `total` there is, and the block opens.", "A condição lê o único `total` que há, e o bloco se abre.")),
            Step(line: 3, outer: 10, inner: 0, open: true, changed: true, note: lang.t("`:=` creates **another** `total`, inside the block. From here on, the name reaches this one.", "O `:=` cria **outro** `total`, dentro do bloco. Daqui em diante, o nome alcança este.")),
            Step(line: 4, outer: 10, inner: 1, open: true, changed: true, note: lang.t("`total++` changes the inner one. The outer one is still there, hidden.", "O `total++` muda o de dentro. O de fora continua lá, escondido.")),
            Step(line: 5, outer: 10, inner: 1, open: true, printed: 1, note: lang.t("Inside, it prints 1.", "Dentro, imprime 1.")),
            Step(line: 6, outer: 10, uses: false, printed: 1, note: lang.t("The block closes, and its `total` goes away with it.", "O bloco se fecha, e o `total` dele vai junto.")),
            Step(line: 7, outer: 10, printed: 2, note: lang.t("Outside, the name reaches the first `total` again, which nobody changed.", "Fora, o nome volta a alcançar o primeiro `total`, que ninguém mudou.")),
        ]
    }

    private var changed: [Step] {
        [
            Step(line: 1, outer: 10, changed: true, note: lang.t("The outer `total` is born, with 10.", "Nasce o `total` de fora, com 10.")),
            Step(line: 2, outer: 10, open: true, note: lang.t("The condition reads the only `total` there is, and the block opens.", "A condição lê o único `total` que há, e o bloco se abre.")),
            Step(line: 3, outer: 0, open: true, changed: true, note: lang.t("`=` creates nothing: it looks for the name from the inside out, and changes the one it finds.", "O `=` não cria nada: procura o nome de dentro para fora, e muda o que achar.")),
            Step(line: 4, outer: 1, open: true, changed: true, note: lang.t("`total++` changes the same one.", "O `total++` muda o mesmo.")),
            Step(line: 5, outer: 1, open: true, printed: 1, note: lang.t("Inside, it prints 1.", "Dentro, imprime 1.")),
            Step(line: 6, outer: 1, uses: false, printed: 1, note: lang.t("The block closes. There was no variable in it.", "O bloco se fecha. Não havia variável nenhuma nele.")),
            Step(line: 7, outer: 1, printed: 2, note: lang.t("Outside, the change is there.", "Fora, a mudança está lá.")),
        ]
    }

    private func sketch(_ step: Step) -> Sketch {
        var sketch = Sketch()
        let hidden = step.inner != nil
        sketch.boxes = [.init(id: "main", rect: CGRect(x: 0, y: 0, width: 300, height: 164), title: "main", titleTint: GoInk.function)]
        sketch.labels = [.init(id: "outer", text: hidden ? lang.t("total, hidden", "total, escondido") : "total", at: CGPoint(x: 280, y: 13), anchor: .trailing, tint: hidden ? Theme.tertiary : Theme.text, size: 12, mono: true)]
        sketch.cells = [.init(id: "outer", text: "\(step.outer)", rect: CGRect(x: 200, y: 24, width: 80, height: 34), look: hidden ? .dim : step.changed ? .lit : .plain, size: 16)]
        if step.open {
            sketch.boxes.append(.init(id: "if", rect: CGRect(x: 12, y: 74, width: 276, height: 80), tint: GoInk.type, title: "if", titleTint: GoInk.type))
            if let inner = step.inner {
                sketch.labels.append(.init(id: "inner", text: "total", at: CGPoint(x: 280, y: 90), anchor: .trailing, tint: Theme.text, size: 12, mono: true))
                sketch.cells.append(.init(id: "inner", text: "\(inner)", rect: CGRect(x: 200, y: 101, width: 80, height: 34), look: step.changed ? .lit : .plain, size: 16))
            }
        }
        guard step.uses else { return sketch }
        // The name the line uses, and the variable it reaches.
        let y: CGFloat = step.open ? 101 : 24
        sketch.cells.append(.init(id: "name", text: "total", rect: CGRect(x: 26, y: y, width: 66, height: 34), tint: GoInk.function, size: 13))
        sketch.wires = [.init(id: "reach", from: CGPoint(x: 94, y: y + 17), to: CGPoint(x: 197, y: (hidden ? 101 : 24) + 17), look: step.changed ? .lit : .plain, bend: .across, tail: true)]
        return sketch
    }
}

// MARK: - The first true one

private struct SwitchWalkFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var temperature = 25
    @State private var swapped = false

    var body: some View {
        let t = photographed.map { [25, 35, 3][min($0, 2)] } ?? temperature, swapped = photographed == 1 || swapped
        let walk = SwitchWalk(temperature: t, swapped: swapped, lang)
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                GoKnob(label: "t", value: Binding(get: { t }, set: { temperature = $0 }), range: 0...40, tint: GoInk.function)
                Button(lang.t("Swap the first two", "Trocar os dois primeiros")) { self.swapped.toggle() }.figureControls()
            }
            .frame(maxWidth: 440 * scale.figureScale)
            VStack(alignment: .leading, spacing: 6) {
                GoSnippet.text("switch {", 13 * scale.figureScale).padding(.leading, 10)
                ForEach(Array(walk.cases.enumerated()), id: \.element.id) { index, item in row(walk, index, item) }
            }
            .frame(maxWidth: 440 * scale.figureScale)
            FigureNote(note(walk, swapped), reserving: notes, lines: .center).frame(maxWidth: 520)
        }
        .glides([walk.winner, swapped ? 1 : 0], over: 0.3)
    }

    private func row(_ walk: SwitchWalk, _ index: Int, _ item: SwitchWalk.Case) -> some View {
        let outcome = walk.outcome(index), shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = outcome == .yes ? Theme.pass : outcome == .no ? GoInk.now : Theme.tertiary
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                GoSnippet.text(item.code, 13 * scale.figureScale)
                GoSnippet.text("    fmt.Println(\"\(item.word)\")", 13 * scale.figureScale)
            }
            .fixedSize()
            .opacity(outcome == .untested ? 0.45 : 1)
            Spacer(minLength: 0)
            Text(verbatim: verdict(outcome, item, walk.temperature))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: outcome == .untested ? .regular : .semibold))
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .background(tint.opacity(outcome == .yes ? 0.18 : 0.05), in: shape)
        .overlay(shape.strokeBorder(outcome == .yes ? tint : Theme.hairline, lineWidth: outcome == .yes ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func verdict(_ outcome: SwitchWalk.Outcome, _ item: SwitchWalk.Case, _ t: Int) -> String {
        switch outcome {
        case .untested: lang.t("not even tested", "nem testado")
        case .yes: item.limit == nil ? lang.t("nobody else matched", "ninguém mais bateu") : "\(t) >= \(item.limit!): true"
        case .no: "\(t) >= \(item.limit ?? 0): false"
        }
    }

    private var notes: [String] {
        SwitchWalk.samples(lang).enumerated().map { note($0.element, $0.offset >= 5) }
    }

    private func note(_ walk: SwitchWalk, _ swapped: Bool) -> String {
        let t = walk.temperature
        if swapped, t >= 30 {
            return lang.t("In this order, `t >= 20` comes first and keeps the \(t). The case for hot weather never runs.", "Nesta ordem, o `t >= 20` vem antes e fica com o \(t). O caso do calor nunca roda.")
        }
        switch walk.winner {
        case 1 where !swapped:
            return lang.t("Whoever gets to the second case is already below 30: it doesn't need to say `t < 30`.", "Quem chega ao segundo caso já está abaixo de 30: ele não precisa dizer `t < 30`.")
        case 3:
            return lang.t("None of the three is true, and what is left is the `default`.", "Nenhum dos três é verdadeiro, e sobra o `default`.")
        default:
            return lang.t("The first true case wins, and those below it aren't even evaluated.", "O primeiro caso verdadeiro vence, e os de baixo nem são calculados.")
        }
    }
}
