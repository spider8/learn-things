import CodeUI
import LearnCore
import LearnUI
import SwiftUI

enum FunctionFigures: String, FigureGroup {
    case callFrames = "call-frames"
    case twoOutputs = "two-outputs"

    var body: some View {
        switch self {
        case .callFrames: FramesFigure()
        case .twoOutputs: OutputsFigure()
        }
    }
}

// MARK: Escopo dinâmico

/// `somar` chama `mostrar`, que procura `total` de cima para baixo. O teste roda o programa da figura.
nonisolated struct FramesSketch: Sendable {
    let local: Bool
    let lang: AppLanguage

    var add: String { lang.t("add", "somar") }
    var show: String { lang.t("show", "mostrar") }

    var program: String {
        """
        total=100
        \(show)() { echo "$total"; }
        \(add)() {
          \(local ? "local n total=0" : "total=0")
          for n in "$@"; do total=$((total + n)); done
          \(show)
        }
        \(add) 1 2 3
        \(show)
        """
    }

    struct State: Sendable {
        let line: Int
        /// Do script à chamada mais nova; `nil` é um quadro sem `total`.
        let frames: [(name: String, total: Int?)]
        /// O quadro em que a busca parou.
        var found: Int?
        var output = ""
    }

    var states: [State] {
        let script = { (total: Int) in (name: "script", total: Int?.some(total)) }, outer = local ? 100 : 0, inner = { (total: Int) in local ? total : nil }
        let call = "\(add) 1 2 3"
        return [
            State(line: 1, frames: [script(100)]),
            State(line: 8, frames: [script(100), (call, nil)]),
            State(line: 4, frames: [script(outer), (call, inner(0))]),
            State(line: 5, frames: [script(local ? 100 : 6), (call, inner(6))]),
            State(line: 2, frames: [script(local ? 100 : 6), (call, inner(6)), (show, nil)], found: local ? 1 : 0, output: "6"),
            State(line: 9, frames: [script(local ? 100 : 6)], output: "6"),
            State(line: 2, frames: [script(local ? 100 : 6), (show, nil)], found: 0, output: "6\n\(local ? 100 : 6)"),
        ]
    }
}

private struct FramesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var local = true
    @State private var step = 0

    var body: some View {
        let sketch = FramesSketch(local: local, lang: lang), states = sketch.states
        VStack(spacing: 14) {
            SmallSwitch(label: lang.t("with local", "com local"), isOn: $local)
            SteppedFigure(step: $step, notes: notes(sketch), pace: .milliseconds(2300)) { step in
                let state = states[step]
                CodeStage(sketch.program, line: state.line) {
                    VStack(spacing: 10) {
                        stack(state)
                        ScreenText(lang.t("screen", "tela"), state.output, reserving: ["100\n100"])
                    }
                }
            }
        }
    }

    /// A pilha cresce para cima, e a busca desce por ela.
    private func stack(_ state: FramesSketch.State) -> some View {
        let unit = scale.figureScale, wide = 210 * unit, row = 42 * unit, tall = row * 3
        return PinBoard(wide + 26 * unit, tall) {
            ForEach(Array(state.frames.enumerated()), id: \.offset) { index, frame in
                let top = index == state.frames.count - 1, hit = state.found == index
                HStack(spacing: 8) {
                    Mono(frame.name, size: 12, weight: .semibold)
                    Spacer(minLength: 0)
                    if let total = frame.total {
                        Mono("total=\(total)", color: hit ? Theme.text : ShellInk.value, size: 12, weight: hit ? .bold : .medium)
                    } else {
                        SmallText(lang.t("no total", "sem total"), color: Theme.tertiary)
                    }
                }
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .inkBox(hit ? ShellInk.now : top ? ShellInk.program : Theme.tertiary, lit: hit || top)
                .transition(.move(edge: .top).combined(with: .opacity))
                .pin(CGRect(x: 0, y: tall - row * CGFloat(index + 1), width: wide, height: row - 5 * unit))
            }
            if let found = state.found {
                let from = tall - row * (CGFloat(state.frames.count) - 0.5), to = tall - row * (CGFloat(found) + 0.5)
                WireArrow(from: CGPoint(x: wide + 14 * unit, y: from), to: CGPoint(x: wide + 14 * unit, y: to), head: 6)
                    .stroke(ShellInk.now, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: wide + 26 * unit, height: tall)
                    .pin(0, 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func notes(_ sketch: FramesSketch) -> [String] {
        let add = sketch.add, show = sketch.show
        return [
            lang.t("The script creates its `total`.", "O script cria o `total` dele."),
            lang.t("The call to `\(add)` stacks a frame, still with no variable of its own.", "A chamada de `\(add)` empilha um quadro, ainda sem nenhuma variável."),
            local ? lang.t("`local` creates a `total` in this frame. The script's is still 100.", "O `local` cria um `total` neste quadro. O do script continua 100.")
                : lang.t("Without `local`, bash looks for `total`, finds the script's and changes it. The 100 is lost.", "Sem `local`, o bash procura `total`, acha o do script e muda esse. O 100 se perdeu."),
            lang.t("The loop adds 1, 2 and 3 to the `total` it finds first.", "O laço soma 1, 2 e 3 no `total` que encontra primeiro."),
            local ? lang.t("`\(show)` has no `total`. The search goes down one frame and finds that of **whoever called it**: 6.", "`\(show)` não tem `total`. A busca desce um quadro e acha o de **quem a chamou**: 6.")
                : lang.t("`\(show)` has no `total`, and neither does `\(add)`. The search goes down to the script: 6.", "`\(show)` não tem `total`, e `\(add)` também não. A busca desce até o script: 6."),
            local ? lang.t("`\(add)` ended, and its frame went away with its `total`.", "`\(add)` terminou, e o quadro foi embora com o `total` dele.") : lang.t("`\(add)` ended, and left the script's `total` changed.", "`\(add)` terminou, e deixou o `total` do script mudado."),
            local ? lang.t("The same `\(show)`, called by the script, finds the script's: 100. The value depends on who called.", "A mesma `\(show)`, chamada pelo script, acha o do script: 100. O valor depende de quem chamou.")
                : lang.t("Called by the script, `\(show)` finds the same `total`: 6. There was only one all along.", "Chamada pelo script, `\(show)` acha o mesmo `total`: 6. Só havia um o tempo todo."),
        ]
    }
}

// MARK: As saídas de uma função

/// Para onde vai cada coisa que a função devolve. O teste roda as duas versões.
nonisolated struct OutputsSketch: Sendable {
    let toErrors: Bool
    let lang: AppLanguage

    var message: String { lang.t("working it out...", "calculando...") }
    var name: String { lang.t("average", "media") }
    var variable: String { lang.t("result", "resultado") }
    var program: String { "\(name)() {\n  echo \"\(message)\"\(toErrors ? " >&2" : "")\n  echo 8.2\n}\n\(variable)=$(\(name))" }
    var captured: [String] { toErrors ? ["8.2"] : [message, "8.2"] }
    var screen: [String] { toErrors ? [message] : [] }
}

private struct OutputsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var toErrors = false

    var body: some View {
        let sketch = OutputsSketch(toErrors: toErrors, lang: lang)
        VStack(spacing: 14) {
            SmallSwitch(label: lang.t("message with >&2", "mensagem com >&2"), isOn: $toErrors)
            ZStack(alignment: .topLeading) {
                ScriptText(OutputsSketch(toErrors: true, lang: lang).program, size: 12.5).hidden()
                ScriptText(sketch.program, size: 12.5)
            }
            WithWidth { width in board(sketch, min(width, 520 * scale.figureScale)) }
            Verdict(toErrors ? .good : .bad, toErrors ? lang.t("the variable holds only the result", "a variável tem só o resultado") : lang.t("the message became part of the result", "a mensagem virou parte do resultado"))
        }
        .moves(toErrors)
    }

    private func board(_ sketch: OutputsSketch, _ wide: CGFloat) -> some View {
        let unit = scale.figureScale, row = 52 * unit, left = min(140 * unit, wide * 0.3), right = min(230 * unit, wide * 0.58)
        // A mensagem e o 8.2 cabem lado a lado na caixa da variável, também com a letra grande na coluna estreita.
        let small = min(unit, right / (CGFloat(sketch.message.count) * 6.95 + 72))
        let middle = { (index: Int) in row * (CGFloat(index) + 0.5) }
        return PinBoard(wide, row * 3) {
            ForEach(0..<3, id: \.self) { index in
                let tint = [ShellInk.program, ShellInk.error, ShellInk.value][index]
                HStack(spacing: 6) {
                    Mono(["1", "2", "$?"][index], color: tint, size: 13, weight: .bold)
                    SmallText([lang.t("output", "saída"), lang.t("errors", "erros"), lang.t("status", "código")][index], color: Theme.text)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .frame(maxHeight: .infinity)
                .inkBox(tint, lit: false)
                .pin(CGRect(x: 0, y: row * CGFloat(index) + 9 * unit, width: left, height: row - 18 * unit))
                WireArrow(from: CGPoint(x: left + 3, y: middle(index)), to: CGPoint(x: wide - right - 4, y: middle(index)), head: 6)
                    .stroke(tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: wide, height: row * 3)
                    .pin(0, 0)
                VStack(alignment: .leading) {
                    SmallText([sketch.variable, lang.t("the screen", "a tela"), lang.t("whoever called", "quem chamou")][index]).padding(.leading, 8).padding(.top, 3)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .inkBox(tint, lit: index == 0, radius: Theme.innerRadius)
                .pin(CGRect(x: wide - right, y: row * CGFloat(index) + 3 * unit, width: right, height: row - 6 * unit))
            }
            piece("8.2", good: true, small).pin(wide - 8 * unit, middle(0) + 7 * unit, .trailing)
            // A mensagem é a mesma: muda o descritor por onde ela sai.
            piece(sketch.message, good: toErrors, small).pin(wide - (toErrors ? 8 * unit : 8 * unit + 40 * small), middle(toErrors ? 1 : 0) + 7 * unit, .trailing)
            piece("0", good: true, small).pin(wide - 8 * unit, middle(2) + 7 * unit, .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(sketch.variable): \(sketch.captured.joined(separator: ", ")). " + lang.t("Screen: ", "Tela: ") + (sketch.screen.first ?? lang.t("nothing", "nada")))
    }

    private func piece(_ text: String, good: Bool, _ unit: CGFloat) -> some View {
        Mono(text, size: 11.5, weight: .semibold)
            .environment(\.textScale, unit)
            .padding(.horizontal, 6)
            .frame(height: 21 * unit)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .inkBox(good ? Theme.secondary : Theme.fail, lit: !good, radius: Theme.chipRadius)
    }
}
