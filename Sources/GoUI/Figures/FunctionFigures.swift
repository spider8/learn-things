import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// One call on top of another, what is left for the end of each, and what outlives it.
enum FunctionFigures: String, FigureGroup {
    case stack = "call-stack"
    case deferred = "defer-stack"
    case closure = "closure-variable"

    var body: some View {
        switch self {
        case .stack: CallStackFigure()
        case .deferred: DeferStackFigure()
        case .closure: ClosureVariableFigure()
        }
    }
}

// MARK: - Factorial

private struct CallStackFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var n = 4


    var body: some View {
        let walk = FactorialWalk(n: n), program = FactorialWalk.program(n)
        VStack(spacing: 14) {
            FigurePicker(label: "n", selection: $n, options: [1, 4, 6].map { ($0, "Factorial(\($0))") })
            FigureSteps(notes: walk.steps.map { note($0, walk) }) { index in
                let step = walk.steps[index]
                CodeStage(program.code, line: line(step)) {
                    VStack(alignment: .leading, spacing: 12) {
                        ZStack(alignment: .topLeading) {
                            CallStack(frames(walk.steps[n])).hidden().accessibilityHidden(true)
                            CallStack(frames(step))
                        }
                        FigureOutput(step.finished ? program.output : "")
                    }
                }
            }
            .id(n)
        }
    }

    private func line(_ step: FactorialWalk.Step) -> Int {
        guard let top = step.depth.last else { return 9 }
        return top == 1 ? 3 : 5
    }

    private func frames(_ step: FactorialWalk.Step) -> [CallFrame] {
        let main = CallFrame("main", state: step.finished ? .running : .waiting("Factorial(\(n))"))
        return [main] + step.depth.map { k in
            let state: CallFrame.State = if k == step.depth.last, let result = step.result { .returning("\(result)") } else { .waiting("Factorial(\(k - 1))") }
            return CallFrame("Factorial(\(k))", slots: [("n", "\(k)")], state: state)
        }
    }

    private func note(_ step: FactorialWalk.Step, _ walk: FactorialWalk) -> String {
        guard let top = step.depth.last else {
            return step.finished
                ? lang.t("Only `main` is left on the stack, with the result.", "Só a `main` continua na pilha, com o resultado.")
                : lang.t("`main` calls `Factorial(\(n))` and waits.", "A `main` chama `Factorial(\(n))` e espera.")
        }
        guard let result = step.result else {
            return lang.t("\(top) is greater than 1: before multiplying, it needs `Factorial(\(top - 1))`. The call stops halfway, with its `n` kept.",
                          "\(top) é maior que 1: antes de multiplicar, ele precisa de `Factorial(\(top - 1))`. A chamada para no meio, com o seu `n` guardado.")
        }
        if top == 1 {
            return lang.t("The base case answers without calling anybody. The stack stops growing.", "O caso base responde sem chamar ninguém. A pilha para de crescer.")
        }
        return lang.t("The call above ended and gave \(result / top). This one multiplies by its own `n`: \(top) × \(result / top) = \(result).",
                      "A chamada de cima terminou e entregou \(result / top). Esta multiplica pelo `n` dela: \(top) × \(result / top) = \(result).")
    }
}

// MARK: - defer

private struct DeferStackFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var scene = Scene.order

    private enum Scene { case order, result }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: "defer", selection: $scene, options: [
                (.order, lang.t("order and arguments", "ordem e argumentos")),
                (.result, lang.t("changing the result", "mexer no resultado")),
            ])
            switch scene {
            case .order: DeferOrder()
            case .result: DeferResult()
            }
        }
    }
}

private struct DeferOrder: View {
    @Environment(\.appLanguage) private var lang

    private struct Step {
        let line: Int
        let level: Int
        /// How many deferred calls are on the stack.
        let pending: Int
        /// The deferred call that just ran.
        var ran: Int?
        let note: String
    }

    private var steps: [Step] {
        return [
            Step(line: 1, level: 1, pending: 0, note: lang.t("The function starts with nothing deferred.", "A função começa sem nada adiado.")),
            Step(line: 2, level: 1, pending: 1, note: lang.t("The call goes to the pile with the argument already computed: 1.", "A chamada vai para a pilha com o argumento já calculado: 1.")),
            Step(line: 3, level: 2, pending: 1, note: lang.t("`level` changes, and the 1 on the pile doesn't.", "O `level` muda, e o 1 da pilha não.")),
            Step(line: 4, level: 2, pending: 2, note: lang.t("B goes on top of A, with the 2 of now.", "B vai para cima de A, com o 2 de agora.")),
            Step(line: 5, level: 3, pending: 2, note: lang.t("`level` changes again.", "O `level` muda de novo.")),
            Step(line: 6, level: 3, pending: 3, note: lang.t("This one takes no argument: it keeps a link to the variable, not a number.", "Esta não recebe argumento: ela guarda um fio até a variável, e não um número.")),
            Step(line: 9, level: 3, pending: 3, note: lang.t("The body ends. Only now does the pile start to come off.", "O corpo termina. Só agora a pilha começa a sair.")),
            Step(line: 7, level: 3, pending: 2, ran: 2, note: lang.t("The last one in is the first out, and it reads the variable now: 3.", "A última a entrar é a primeira a sair, e lê a variável agora: 3.")),
            Step(line: 4, level: 3, pending: 1, ran: 1, note: lang.t("B prints the 2 it kept.", "B escreve o 2 que guardou.")),
            Step(line: 2, level: 3, pending: 0, ran: 0, note: lang.t("A prints 1. The function returns.", "A escreve 1. A função volta.")),
        ]
    }

    var body: some View {
        let steps = steps, program = DeferPrograms.order(lang)
        let printed = program.output.components(separatedBy: "\n")
        FigureSteps(notes: steps.map(\.note)) { index in
            SketchStage(program: program.code, line: steps[index].line, sketch: sketch(steps[index]), size: CGSize(width: 300, height: 178), spoken: steps[index].note,
                        output: printed.prefix(max(index - 5, 0)).joined(separator: "\n"), outputs: [program.output])
        }
    }

    private func sketch(_ step: Step) -> Sketch {
        var sketch = Sketch()
        sketch.labels.append(.init(id: "level", text: "level", at: CGPoint(x: 0, y: 14), anchor: .leading, tint: GoInk.function, size: 13, strong: true, mono: true))
        sketch.cells.append(.init(id: "value", text: "\(step.level)", rect: CGRect(x: 54, y: 0, width: 34, height: 28), look: step.pending == 2 && step.ran == 2 || [1, 3, 5].contains(step.line) && step.ran == nil ? .lit : .plain))
        sketch.labels.append(.init(id: "pile", text: lang.t("deferred", "adiados"), at: CGPoint(x: 0, y: 46), size: 11.5, strong: true))
        // The stack grows upward, on top of the floor line.
        sketch.wires.append(.init(id: "floor", from: CGPoint(x: 0, y: 170), to: CGPoint(x: 208, y: 170), tint: GoInk.spare, tip: false))
        let calls = ["Println(\"A:\", 1)", "Println(\"B:\", 2)", "func() { … }()"]
        for (i, call) in calls.enumerated() where i < step.pending || i == step.ran {
            let out = i == step.ran
            let newest = step.ran == nil && i == step.pending - 1 && [2, 4, 6].contains(step.line)
            sketch.cells.append(.init(id: "call-\(i)", text: call, rect: CGRect(x: out ? 92 : 4, y: 136 - CGFloat(i) * 34, width: 200, height: 30), tint: GoInk.later, look: out || newest ? .lit : .plain, size: 12.5))
        }
        if step.pending == 3 || step.ran == 2 {
            sketch.wires.append(.init(id: "link", from: CGPoint(x: step.ran == 2 ? 250 : 204, y: step.ran == 2 ? 67 : 83), to: CGPoint(x: 90, y: 14), look: step.ran == 2 || step.line == 6 ? .lit : .plain, bend: .around, tail: true))
        }
        return sketch
    }
}

private struct DeferResult: View {
    @Environment(\.appLanguage) private var lang

    private struct Step {
        let line: Int
        /// `r` and each one's result; nil while they don't exist.
        var named: Int?
        var local: Int?
        var result: Int?
        var pending = [false, false]
        /// What changed: the highlighted cell.
        var lit = ""
        let note: String
    }

    private var steps: [Step] {
        [
            Step(line: 1, named: 0, lit: "named", note: lang.t("The result is called `r`: it is a variable, and it starts at zero.", "O resultado se chama `r`: é uma variável, e começa em zero.")),
            Step(line: 2, named: 0, pending: [true, false], lit: "later-0", note: lang.t("The function that doubles `r` is left for the end.", "A função que dobra `r` fica para o fim.")),
            Step(line: 3, named: 21, pending: [true, false], lit: "named", note: lang.t("First time: `return 21` writes 21 to the result. The function hasn't returned yet.", "Primeiro tempo: o `return 21` grava 21 no resultado. A função ainda não voltou.")),
            Step(line: 2, named: 42, lit: "named", note: lang.t("Second time: the deferred function runs, and doubles the result itself. The caller receives 42.", "Segundo tempo: o adiado roda, e dobra o próprio resultado. Quem chamou recebe 42.")),
            Step(line: 7, named: 42, local: 21, lit: "local", note: lang.t("Here `r` is an ordinary variable, and the result has no name.", "Aqui `r` é uma variável comum, e o resultado não tem nome.")),
            Step(line: 8, named: 42, local: 21, pending: [false, true], lit: "later-1", note: lang.t("The same deferred function, over the ordinary `r`.", "O mesmo adiado, sobre o `r` comum.")),
            Step(line: 9, named: 42, local: 21, result: 21, pending: [false, true], lit: "result", note: lang.t("`return r` copies 21 to the result.", "O `return r` copia o 21 para o resultado.")),
            Step(line: 8, named: 42, local: 42, result: 21, lit: "local", note: lang.t("The deferred function doubles `r`, and the result was already written: the caller receives 21.", "O adiado dobra `r`, e o resultado já estava gravado: quem chamou recebe 21.")),
            Step(line: 13, named: 42, local: 42, result: 21, note: lang.t("Only what has a name can be changed after the `return`.", "Só o que tem nome pode ser mudado depois do `return`.")),
        ]
    }

    var body: some View {
        let steps = steps, program = DeferPrograms.result
        FigureSteps(notes: steps.map(\.note)) { index in
            SketchStage(program: program.code, line: steps[index].line, sketch: sketch(steps[index]), size: CGSize(width: 316, height: 168), spoken: steps[index].note,
                        output: index == steps.count - 1 ? program.output : "", outputs: [program.output])
        }
    }

    private func sketch(_ step: Step) -> Sketch {
        var sketch = Sketch()
        func column(_ i: Int, _ name: String, slots: [(id: String, title: String, value: Int?, row: Int)], live: Bool) {
            let x = CGFloat(i) * 162
            sketch.boxes.append(.init(id: "box-\(i)", rect: CGRect(x: x, y: 0, width: 154, height: 168), look: live ? .plain : .dim, title: name, titleTint: GoInk.function))
            sketch.labels.append(.init(id: "defer-\(i)", text: "defer", at: CGPoint(x: x + 10, y: 45), anchor: .leading, tint: GoInk.later, size: 12, mono: true))
            let id = "later-\(i)"
            sketch.cells.append(.init(id: id, text: step.pending[i] ? "r *= 2" : "", rect: CGRect(x: x + 74, y: 31, width: 68, height: 28), tint: GoInk.later, look: step.pending[i] ? (step.lit == id ? .lit : .plain) : .hollow, size: 12))
            for slot in slots {
                let y = 74 + CGFloat(slot.row) * 46
                sketch.labels.append(.init(id: "title-\(slot.id)", text: slot.title, at: CGPoint(x: x + 10, y: y + 15), anchor: .leading, tint: Theme.text, size: 12, mono: slot.title == "r"))
                sketch.cells.append(.init(id: slot.id, text: slot.value.map(String.init) ?? "", rect: CGRect(x: x + 74, y: y, width: 68, height: 30), look: slot.value == nil ? .hollow : step.lit == slot.id ? .lit : .plain, size: 14))
            }
        }
        let result = lang.t("result", "resultado")
        column(0, "Named", slots: [("named", result, step.named, 1)], live: step.local == nil || step.line == 13)
        column(1, "Unnamed", slots: [("local", "r", step.local, 0), ("result", result, step.result, 1)], live: step.local != nil)
        // The name of the first one's result.
        sketch.labels.append(.init(id: "r", text: "r =", at: CGPoint(x: 10, y: 118), anchor: .leading, tint: Theme.text, size: 12, mono: true))
        return sketch
    }
}

// MARK: - Closures

private struct ClosureVariableFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let program = ClosureProgram.counter
        ProgramPlayer(program.code, steps: [
            ProgramStep(line: 2, memory: "main\nCounter\n  n: -> n1\nheap\n  n1: 0", output: "",
                        note: lang.t("The compiler sees that `n` will be used after `Counter` ends, and creates it on the heap from the start: `moved to heap: n`.",
                                     "O compilador vê que `n` vai ser usado depois que `Counter` terminar, e já o cria no heap: `moved to heap: n`.")),
            ProgramStep(line: 10, memory: "main\n  next: -> n1\nheap\n  n1: 0", output: "",
                        note: lang.t("`Counter` ended and its frame is gone. `n` stays, because `next` points to it.",
                                     "`Counter` terminou, e o quadro dela sumiu. O `n` fica, porque `next` aponta para ele.")),
            ProgramStep(line: 4, memory: "main\n  next: -> n1\nnext()\n  n: -> n1\nheap\n  n1: 1", output: "",
                        note: lang.t("The first call finds the same `n` and leaves it at 1.", "A primeira chamada acha o mesmo `n` e o deixa em 1.")),
            ProgramStep(line: 4, memory: "main\n  next: -> n1\nnext()\n  n: -> n1\nheap\n  n1: 2", output: "",
                        note: lang.t("The second continues from there.", "A segunda continua de onde ele estava.")),
            ProgramStep(line: 11, memory: "main\n  next: -> n1\nheap\n  n1: 3", output: "1 2 3",
                        note: lang.t("After the third, `n` is 3.", "Depois da terceira, o `n` vale 3.")),
            ProgramStep(line: 12, memory: "main\n  next: -> n1\n  other: -> n2\nheap\n  n1: 3\n  n2: 0", output: "1 2 3",
                        note: lang.t("Another call to `Counter`, another `n`. The two closures share nothing.", "Outra chamada a `Counter`, outro `n`. As duas closures não dividem nada.")),
            ProgramStep(line: 13, memory: "main\n  next: -> n1\n  other: -> n2\nheap\n  n1: 4\n  n2: 1", output: "1 2 3\n1 4",
                        note: lang.t("`other()` gives 1 and `next()` gives 4: each one counts on its own.", "`other()` dá 1 e `next()` dá 4: cada uma conta por si.")),
        ])
    }
}
