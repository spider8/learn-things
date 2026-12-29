import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O laço e a função que lhe entrega os valores.
enum IteratorFigures: String, FigureGroup {
    case iteratorYield = "iterator-yield"

    var body: some View { IteratorYieldFigure() }
}

private struct IteratorYieldFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var stubborn = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Version of the function", "Versão da função"), selection: $stubborn, options: [
                (false, "if !yield(i)"), (true, "yield(i)"),
            ])
            YieldSteps(stubborn: stubborn).id(stubborn)
        }
    }
}

private struct YieldSteps: View {
    /// O que passa entre os dois lados num passo.
    private enum Signal: Equatable { case none, start, value(Int), answer(Bool) }

    private struct Step {
        let line: Int
        /// Quem está com a vez.
        let inFunction: Bool
        var signal = Signal.none
        var printed = 0
        var fails = false
        let note: String
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let stubborn: Bool

    var body: some View {
        let program = FigureProgram.yielding(stubborn: stubborn, lang), steps = steps
        FigureSteps(notes: steps.map(\.note)) { index in
            let step = steps[index]
            CodeStage(program.code, line: step.line, fails: step.fails) {
                VStack(alignment: .leading, spacing: 14) {
                    turns(step)
                    ZStack(alignment: .topLeading) {
                        FigureOutput("0\n1").hidden().accessibilityHidden(true)
                        FigureOutput((0..<step.printed).map(String.init).joined(separator: "\n"))
                    }
                }
            }
        }
    }

    /// A função em cima, o laço embaixo, e o que passa de um para o outro no meio.
    private func turns(_ step: Step) -> some View {
        let s = scale.figureScale
        return VStack(spacing: 4) {
            side(lang.t("the function", "a função"), symbol: "function", tint: TokenPalette.identifier, active: step.inFunction, fails: step.fails)
            HStack(spacing: 0) {
                lane(down: true, lit: down(step.signal), text: downText(step.signal), tint: TokenPalette.number)
                lane(down: false, lit: up(step.signal), text: upText(step.signal), tint: step.signal == .answer(false) ? Theme.fail : Theme.pass)
            }
            .frame(height: 56 * s)
            side(lang.t("the loop body", "o corpo do laço"), symbol: "repeat", tint: TokenPalette.keyword, active: !step.inFunction, fails: false)
        }
        .frame(width: 210 * s)
    }

    private func side(_ name: String, symbol: String, tint: Color, active: Bool, fails: Bool) -> some View {
        let tint = fails ? Theme.fail : tint
        return HStack(spacing: 7) {
            Image(systemName: symbol).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(active ? tint : Theme.secondary)
            Text(name).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: active ? .semibold : .regular)).foregroundStyle(active ? Theme.text : Theme.secondary)
            Spacer(minLength: 4)
            Text(fails ? lang.t("panic", "pânico") : active ? lang.t("running", "rodando") : lang.t("waiting", "esperando"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(active ? tint : Theme.secondary)
        }
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .tintedBox(tint, lit: active)
        .accessibilityElement(children: .combine)
    }

    private func lane(down: Bool, lit: Bool, text: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: down ? "arrow.down" : "arrow.up")
                .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(lit ? tint : Theme.tertiary.opacity(0.5))
            VStack(alignment: .leading, spacing: 1) {
                Text(down ? lang.t("value", "valor") : lang.t("answer", "resposta"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                Text(verbatim: text)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(tint)
                    .opacity(lit ? 1 : 0)
                    .fixedSize()
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lit ? (down ? lang.t("value \(text)", "valor \(text)") : lang.t("answer \(text)", "resposta \(text)")) : "")
        .accessibilityHidden(!lit)
    }

    private func down(_ signal: Signal) -> Bool { if case .value = signal { true } else { false } }
    private func up(_ signal: Signal) -> Bool { if case .answer = signal { true } else { false } }
    private func downText(_ signal: Signal) -> String { if case .value(let value) = signal { "\(value)" } else { "0" } }
    private func upText(_ signal: Signal) -> String { if case .answer(let answer) = signal { "\(answer)" } else { "true" } }

    private var steps: [Step] {
        let count = lang.t("Count", "Contar")
        // A versão que confere tem duas linhas a mais dentro da função.
        let loop = stubborn ? 9 : 11
        func turn(_ value: Int) -> [Step] {
            [Step(line: 4, inFunction: true, signal: .value(value), printed: value,
                  note: value == 0
                    ? lang.t("`yield(0)` calls the loop body with `v` equal to 0. The function stops there and waits for it to return.", "`yield(0)` chama o corpo do laço com `v` valendo 0. A função para ali e espera ele voltar.")
                    : lang.t("The function goes on from where it was: `i` is still there, now equal to 1.", "A função continua de onde estava: o `i` continua lá, agora valendo 1.")),
             Step(line: loop + 4, inFunction: false, printed: value + 1,
                  note: lang.t("The loop body runs with `v` equal to \(value).", "O corpo do laço roda com `v` valendo \(value).")),
             Step(line: 4, inFunction: true, signal: .answer(true), printed: value + 1,
                  note: lang.t("The body got to the end. `yield` returns `true`: the loop wants one more.", "O corpo chegou ao fim. O `yield` devolve `true`: o laço quer mais um."))]
        }
        let start = Step(line: loop, inFunction: true, signal: .start,
                         note: lang.t("`range` calls the function that `\(count)(5)` returned, and hands it the loop body as `yield`.", "O `range` chama a função que `\(count)(5)` devolveu, e entrega a ela o corpo do laço como `yield`."))
        let ending = [
            Step(line: 4, inFunction: true, signal: .value(2), printed: 2, note: lang.t("The third value goes out: `yield(2)`.", "O terceiro valor sai: `yield(2)`.")),
            Step(line: loop + 2, inFunction: false, printed: 2, note: lang.t("The body reaches `break`. The loop doesn't want anything else.", "O corpo chega ao `break`. O laço não quer mais nada.")),
        ]
        let last = stubborn
            ? [Step(line: 4, inFunction: true, signal: .answer(false), printed: 2, note: lang.t("`yield` returned `false`, and the function didn't look.", "O `yield` devolveu `false`, e a função não olhou.")),
               Step(line: 4, inFunction: true, printed: 2, fails: true, note: lang.t("It called `yield(3)` for a loop that is already over, and the program stops with a panic.", "Ela chamou `yield(3)` para um laço que já acabou, e o programa para com um pânico."))]
            : [Step(line: 5, inFunction: true, signal: .answer(false), printed: 2, note: lang.t("`yield` returns `false`, and the function takes the hint and returns. Its `defer`, if it had one, would run here.", "O `yield` devolve `false`, e a função entende o recado e volta. O `defer` dela, se houvesse, rodaria aqui.")),
               Step(line: loop + 5, inFunction: false, printed: 2, note: lang.t("The loop is over, with two values printed. 3 and 4 were never even produced.", "O laço acabou, com dois valores impressos. O 3 e o 4 nem chegaram a ser produzidos."))]
        return [start] + turn(0) + turn(1) + ending + last
    }
}
