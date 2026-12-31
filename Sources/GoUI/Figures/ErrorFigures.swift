import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// One error inside another, and the panic that goes down the stack.
enum ErrorFigures: String, FigureGroup {
    case chain = "error-chain"
    case panic = "panic-unwind"

    var body: some View {
        switch self {
        case .chain: ErrorChainFigure()
        case .panic: PanicUnwindFigure()
        }
    }
}

// MARK: - The chain

private struct ErrorChainFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var question = ErrorQuestion.isSyntax
    @State private var broken = false

    var body: some View {
        let chain = ErrorChain(broken: broken, lang)
        let search = question.search(chain)
        VStack(spacing: 14) {
            GoSnippet(code: ErrorChain.build(broken: broken, lang), size: 12)
            Toggle(isOn: $broken) { Text(MarkdownText.attributed(lang.t("swap the first `%w` for `%v`", "trocar o primeiro `%w` por `%v`"), size: 12 * scale.figureScale)) }
                .toggleStyle(.namedSwitch)
                .figureControls()
            SnippetChoice(selection: $question, options: ErrorQuestion.allCases.map { ($0, $0.code) })
            FigureSteps(notes: (0...search.looked).map { note($0, chain, search) }) { step in
                FittedSketch(sketch: sketch(step, chain, search), size: CGSize(width: 350, height: 206), growth: 1.2, spoken: note(step, chain, search))
            }
            .id([question.code, "\(broken)"])
        }
        .glides(broken)
    }

    private func note(_ step: Int, _ chain: ErrorChain, _ search: (found: Int?, looked: Int)) -> String {
        guard step > 0 else {
            return broken
                ? lang.t("The same message, but the second layer is only text: there is nothing under it.", "A mesma mensagem, mas a segunda camada é só texto: não há nada embaixo dela.")
                : lang.t("Each `%w` keeps the error below it inside. The question starts from the outside.", "Cada `%w` guarda o erro de baixo dentro de si. A pergunta começa por fora.")
        }
        let last = step == search.looked, layer = chain.layers[step - 1]
        if last, search.found != nil {
            return question == .asNumError
                ? lang.t("`true`: this layer has the type of `num`, and it is copied there.", "`true`: esta camada tem o tipo de `num`, e vai para lá.")
                : lang.t("`true`: it is that very value, `strconv.ErrSyntax`.", "`true`: é o próprio valor, `strconv.ErrSyntax`.")
        }
        if last, question == .equals {
            return lang.t("`false`: `==` only looks at the outer layer, and never goes in.", "`false`: o `==` só olha a camada de fora, e nunca entra.")
        }
        if last {
            return broken && question != .isEOF
                ? lang.t("`false`: the chain ends here. What was looked for became text.", "`false`: a corrente acaba aqui. O que se procurava virou texto.")
                : lang.t("`false`: it reached the bottom, and it was none of them.", "`false`: chegou ao fundo, e não era nenhuma.")
        }
        return lang.t("`\(layer.type)`: not this one. One layer in.", "`\(layer.type)`: não é este. Uma camada para dentro.")
    }

    private func sketch(_ step: Int, _ chain: ErrorChain, _ search: (found: Int?, looked: Int)) -> Sketch {
        var sketch = Sketch()
        for (i, layer) in chain.layers.enumerated() {
            let inset = CGFloat(i) * 11, top = CGFloat(i) * 46
            let bottom = 206 - CGFloat(i) * 9
            let current = i == step - 1
            let look: Sketch.Look = current ? (search.found == i ? .right : step == search.looked ? .wrong : .lit) : i < step - 1 ? .dim : .plain
            sketch.boxes.append(.init(id: "layer-\(i)", rect: CGRect(x: inset, y: top, width: 350 - inset * 2, height: bottom - top), tint: GoInk.type, look: look, title: layer.type, titleTint: GoInk.type))
            sketch.labels.append(.init(id: "text-\(i)", text: layer.text, at: CGPoint(x: inset + 8, y: top + 31), anchor: .leading, tint: i < step - 1 ? Theme.tertiary : Theme.text, size: 12))
            if i < step {
                let found = search.found == i
                sketch.labels.append(.init(id: "answer-\(i)", text: found ? lang.t("yes", "sim") : lang.t("no", "não"), at: CGPoint(x: 350 - inset - 10, y: top + 13), anchor: .trailing, tint: found ? Theme.pass : Theme.secondary, size: 12, strong: true))
            }
        }
        return sketch
    }
}

// MARK: - The panic goes down

private struct PanicUnwindFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var recovers = true

    private struct Step {
        let line: Int
        let frames: [CallFrame]
        /// How many lines are already on screen.
        let printed: Int
        var fails = false
        let note: String
    }

    var body: some View {
        let program = recovers ? PanicPrograms.recovered(lang) : PanicPrograms.loose(lang)
        let steps = recovers ? recovered(program) : loose(program)
        let output = program.output.components(separatedBy: "\n") + (recovers ? [] : ["panic: \(program.failure ?? "")"])
        VStack(spacing: 14) {
            FigurePicker(label: "recover", selection: $recovers, options: [
                (true, lang.t("b recovers", "b recupera")),
                (false, lang.t("nobody recovers", "ninguém recupera")),
            ])
            FigureSteps(notes: steps.map(\.note)) { index in
                let step = steps[index]
                CodeStage(program.code, line: step.line, fails: step.fails) {
                    VStack(alignment: .leading, spacing: 12) {
                        ZStack(alignment: .topLeading) {
                            CallStack(steps[1].frames, pendingTitle: "defer").hidden().accessibilityHidden(true)
                            CallStack(step.frames, pendingTitle: "defer")
                        }
                        ZStack(alignment: .topLeading) {
                            FigureOutput(output.joined(separator: "\n")).hidden().accessibilityHidden(true)
                            FigureOutput(output.prefix(step.printed).joined(separator: "\n"))
                        }
                    }
                }
            }
            .id(recovers)
        }
    }

    private func print(_ text: String) -> String { "Println(\"\(text)\")" }
    private var broke: String { lang.t("broke", "quebrou") }

    /// The frames from `main` to the requested function; the top one takes the step's state.
    private func frames(_ top: String, _ state: CallFrame.State, spent: Bool = false) -> [CallFrame] {
        let pending = ["a": print(lang.t("defer of a", "defer de a")), "b": recovers ? "recover()" : print(lang.t("defer of b", "defer de b")), "c": print(lang.t("defer of c", "defer de c"))]
        let all = ["main", "a", "b", "c"]
        let count = all.firstIndex(of: top)! + 1
        return all.prefix(count).enumerated().map { i, name in
            let isTop = i == count - 1
            return CallFrame(name, pending: isTop && spent ? [] : pending[name].map { [$0] } ?? [], state: isTop ? state : .waiting("\(all[i + 1])()"))
        }
    }

    private var falling: CallFrame.State { .failing(lang.t("in panic: `\(broke)`", "em pânico: `\(broke)`")) }

    private func start(_ program: CheckedProgram) -> [Step] {
        let line = program.line("panic(")
        return [
            Step(line: line - 1, frames: frames("c", .running), printed: 0, note: lang.t("Four calls on the stack, and three of them left something for the end.", "Quatro chamadas na pilha, e três delas deixaram algo para o fim.")),
            Step(line: line, frames: frames("c", falling), printed: 0, fails: true, note: lang.t("`panic` stops `c` at this line. What comes after it doesn't run.", "O `panic` para a `c` nesta linha. O que vem depois dela não roda.")),
            Step(line: line - 1, frames: frames("c", falling, spent: true), printed: 1, note: lang.t("Before leaving, `c` runs what it had deferred.", "Antes de sair, a `c` roda o que tinha adiado.")),
            Step(line: program.line("\tc()"), frames: frames("b", falling), printed: 1, fails: true, note: lang.t("`c` leaves the stack, and the panic goes on in `b`, at the line of the call.", "A `c` sai da pilha, e o pânico continua na `b`, na linha da chamada.")),
        ]
    }

    private func recovered(_ program: CheckedProgram) -> [Step] {
        start(program) + [
            Step(line: program.line("recover()"), frames: frames("b", .running, spent: true).dropLast() + [CallFrame("b", slots: [("recover()", broke)])], printed: 2,
                 note: lang.t("The deferred function of `b` calls `recover`, which takes the value and ends the panic.", "O adiado da `b` chama o `recover`, que pega o valor e acaba com o pânico.")),
            Step(line: program.line("\tb()"), frames: frames("a", .running), printed: 2,
                 note: lang.t("`b` doesn't resume: it returns from there, and `end of b` never comes out.", "A `b` não continua: ela volta dali mesmo, e o `fim de b` nunca sai.")),
            Step(line: program.line(lang.t("end of a", "fim de a")), frames: frames("a", .running), printed: 3,
                 note: lang.t("For `a`, the call to `b` simply ended. It carries on.", "Para a `a`, a chamada a `b` só terminou. Ela segue.")),
            Step(line: program.line(lang.t("defer of a", "defer de a")), frames: frames("a", .running, spent: true), printed: 4,
                 note: lang.t("`a` reaches the end, and its deferred call runs as usual.", "A `a` chega ao fim, e o adiado dela roda como sempre.")),
        ]
    }

    private func loose(_ program: CheckedProgram) -> [Step] {
        start(program) + [
            Step(line: program.line(lang.t("defer of b", "defer de b")), frames: frames("b", falling, spent: true), printed: 2,
                 note: lang.t("The deferred call of `b` runs, but nobody calls `recover`.", "O adiado da `b` roda, mas ninguém chama `recover`.")),
            Step(line: program.line(lang.t("defer of a", "defer de a")), frames: frames("a", falling, spent: true), printed: 3,
                 note: lang.t("The same in `a`: stop, run the deferred call, leave.", "O mesmo na `a`: parar, rodar o adiado, sair.")),
            Step(line: program.line("\ta()"), frames: frames("main", falling), printed: 4, fails: true,
                 note: lang.t("There is nobody below `main`. The program ends, with the message and the stack of calls.", "Não há ninguém abaixo da `main`. O programa acaba, com a mensagem e a pilha de chamadas.")),
        ]
    }
}
