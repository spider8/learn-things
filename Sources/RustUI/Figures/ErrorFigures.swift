import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// A figura de "Quando algo dá errado".
enum ErrorFigures: String, FigureGroup {
    case climb = "question-mark-climbs"

    var body: some View { ClimbFigure() }
}

/// O caminho de um erro pelas chamadas: com `?`, um quadro por vez; com `unwrap`, todos.
nonisolated struct ErrorClimb {
    enum Mode: CaseIterable { case good, bad, unwrap }

    /// O que está na porta que o `?` abre ou fecha.
    enum Gate: Equatable {
        case idle
        case arrived(String)
        case passed(String, name: String)
        case left(String)
    }

    struct Frame {
        let name: String
        var slots: [(name: String, value: String)] = []
        var state = CallFrame.State.running
    }

    struct Step {
        let line: Int
        let frames: [Frame]
        var gate = Gate.idle
        var output = ""
        var fails = false
        let note: String
    }

    static let error = "ParseIntError { kind: InvalidDigit }"
    static let panic = "called `Result::unwrap()` on an `Err` value: \(error)"

    let mode: Mode
    let lang: AppLanguage

    var exitCode: Int { mode == .unwrap ? 101 : 0 }
    var second: String { mode == .good ? " 40 " : lang.t("forty", "quarenta") }

    var program: String {
        let add = lang.t("add", "somar"), open = mode == .unwrap ? ".unwrap()" : "?"
        return """
        use std::num::ParseIntError;

        fn \(add)(a: &str, b: &str)
            -> Result<i32, ParseIntError>
        {
            let x: i32 = a.trim().parse()\(open);
            let y: i32 = b.trim().parse()\(open);
            Ok(x + y)
        }

        fn main() {
            println!("{:?}", \(add)("2", "\(second)"));
        }
        """
    }

    var steps: [Step] {
        let add = lang.t("add", "somar"), open = mode == .unwrap ? "unwrap" : "?"
        let main = Frame(name: "main", state: .waiting(add))
        let texts = [("a", "\"2\""), ("b", "\"\(second)\"")]
        func adding(_ slots: [(String, String)], _ state: CallFrame.State = .running) -> Frame { Frame(name: add, slots: slots, state: state) }
        func fails(_ result: String) -> CallFrame.State { .failing(lang.t("returns `\(result)`", "devolve `\(result)`")) }
        func parse(_ slots: [(String, String)], _ result: String) -> [Frame] {
            [main, adding(slots, .waiting("parse")), Frame(name: "parse", state: result.hasPrefix("Ok") ? .returning(result) : fails(result))]
        }
        let withX = texts + [("x", "2")]
        var steps = [
            Step(line: 12, frames: [Frame(name: "main")], note: lang.t("`main` is about to call `\(add)` with two texts.", "O `main` vai chamar `\(add)` com dois textos.")),
            Step(line: 3, frames: [main, adding(texts)], note: lang.t("A new frame on the stack. `main` waits for the answer.", "Um quadro novo na pilha. O `main` espera a resposta.")),
            Step(line: 6, frames: parse(texts, "Ok(2)"), gate: .arrived("Ok(2)"), note: lang.t("`parse` returns a `Result`, not the number.", "O `parse` devolve um `Result`, e não o número.")),
            Step(line: 6, frames: [main, adding(withX)], gate: .passed("Ok(2)", name: "x = 2"),
                 note: lang.t("It is `Ok`: the `\(open)` opens it, hands the 2 to `x`, and the function goes on.", "É `Ok`: o `\(open)` abre, entrega o 2 a `x`, e a função continua.")),
        ]
        switch mode {
        case .good:
            steps += [
                Step(line: 7, frames: parse(withX, "Ok(40)"), gate: .arrived("Ok(40)"), note: lang.t("The same with the second text, now without the spaces.", "O mesmo com o segundo texto, já sem os espaços.")),
                Step(line: 7, frames: [main, adding(withX + [("y", "40")])], gate: .passed("Ok(40)", name: "y = 40"), note: lang.t("`Ok` again: `y` gets the 40.", "`Ok` de novo: `y` recebe o 40.")),
                Step(line: 8, frames: [main, adding(withX + [("y", "40")], .returning("Ok(42)"))], note: lang.t("The function got to the end and returns its own `Ok`.", "A função chegou ao fim e devolve o seu próprio `Ok`.")),
                Step(line: 12, frames: [Frame(name: "main")], output: "Ok(42)", note: lang.t("`main` gets a `Result` too, and shows it.", "O `main` também recebe um `Result`, e o mostra.")),
            ]
        case .bad:
            steps += [
                Step(line: 7, frames: parse(withX, "Err(\(Self.error))"), gate: .arrived("Err(InvalidDigit)"), note: lang.t("`\(second)` is not a number, and `parse` returns an `Err`.", "`\(second)` não é número, e o `parse` devolve um `Err`.")),
                Step(line: 7, frames: [main, adding(withX, fails("Err(\(Self.error))"))], gate: .left("Err(InvalidDigit)"),
                     note: lang.t("It is `Err`: the `?` leaves the function right here. `y` never exists, and `Ok(x + y)` does not run.", "É `Err`: o `?` sai da função aqui mesmo. O `y` nem chega a existir, e `Ok(x + y)` não roda.")),
                Step(line: 12, frames: [Frame(name: "main")], output: "Err(\(Self.error))",
                     note: lang.t("One frame went away, and `main` has the error in its hands. The program goes on.", "Um quadro saiu, e o `main` está com o erro na mão. O programa continua.")),
            ]
        case .unwrap:
            steps += [
                Step(line: 7, frames: parse(withX, "Err(\(Self.error))"), gate: .arrived("Err(InvalidDigit)"), note: lang.t("The same error as before gets to an `unwrap`.", "O mesmo erro de antes chega a um `unwrap`.")),
                Step(line: 7, frames: [main, adding(withX, .failing(lang.t("panicked", "em pânico")))], gate: .left("Err(InvalidDigit)"), output: Self.panic, fails: true,
                     note: lang.t("`unwrap` panics. The message comes out, and the frame starts being taken apart: each value is dropped.", "O `unwrap` entra em pânico. A mensagem sai, e o quadro começa a ser desmontado: cada valor é descartado.")),
                Step(line: 12, frames: [Frame(name: "main", state: .failing(lang.t("taken apart too", "desmontado também")))], output: Self.panic, fails: true,
                     note: lang.t("The panic does not stop at the caller: `main` cannot choose, and its frame goes too.", "O pânico não para em quem chamou: o `main` não escolhe nada, e o quadro dele sai também.")),
                Step(line: 12, frames: [], output: Self.panic, fails: true, note: lang.t("No frame is left, and the program ends with code 101.", "Não sobra quadro nenhum, e o programa acaba com código 101.")),
            ]
        }
        return steps
    }
}

private struct ClimbFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = ErrorClimb.Mode.bad

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Second text", "Segundo texto"), selection: $mode, options: [
                (.good, "\" 40 \""), (.bad, "\"\(lang.t("forty", "quarenta"))\""), (.unwrap, lang.t("with unwrap", "com unwrap")),
            ])
            SameHeight(mode, among: ErrorClimb.Mode.allCases) { mode in
                let climb = ErrorClimb(mode: mode, lang: lang), steps = climb.steps
                FigureSteps(notes: steps.map(\.note), tallest: [4, 5]) { index in
                    CodeStage(climb.program, line: steps[index].line, fails: steps[index].fails) { side(steps[index], climb, last: index == steps.count - 1) }
                }
            }
        }
    }

    private func side(_ step: ErrorClimb.Step, _ climb: ErrorClimb, last: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            door(step.gate)
            CallStack(step.frames.map { CallFrame($0.name, slots: $0.slots, state: $0.state) })
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Output", "Saída"))
                ZStack(alignment: .topLeading) {
                    WrappedOutput(text: climb.steps.map(\.output).max { $0.count < $1.count } ?? "", tint: .clear).accessibilityHidden(true)
                    WrappedOutput(text: step.output, tint: mode == .unwrap ? Theme.fail : Theme.text)
                }
                .fixedSize(horizontal: false, vertical: true)
                ValueChip(name: lang.t("exit code", "código de saída"), value: last ? "\(climb.exitCode)" : "–", tint: climb.exitCode == 0 ? Theme.pass : Theme.fail)
            }
        }
        .frame(width: 300 * scale.figureScale, alignment: .leading)
    }

    /// O `?` como uma porta: o valor segue em frente, ou sai por baixo.
    private func door(_ gate: ErrorClimb.Gate) -> some View {
        let s = scale.figureScale
        let (result, passed, left): (String?, String?, Bool) = switch gate {
        case .idle: (nil, nil, false)
        case .arrived(let result): (result, nil, false)
        case .passed(let result, let name): (result, name, false)
        case .left(let result): (result, nil, true)
        }
        let wide = 300 * s, middle = 160 * s, row = 16 * s, half = (mode == .unwrap ? 34 : 17) * s
        let tint = result == nil ? Theme.tertiary : result!.hasPrefix("Ok") ? Theme.pass : Theme.fail
        return PinBoard(wide, 88 * s) {
            PointerArrow(from: CGPoint(x: middle + half + 3, y: row), to: CGPoint(x: middle + half + 26 * s, y: row))
                .stroke(passed == nil ? Theme.hairline : Theme.pass, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .pin(CGRect(x: 0, y: 0, width: wide, height: 88 * s))
            PointerArrow(from: CGPoint(x: middle, y: row + 18 * s), to: CGPoint(x: middle, y: 60 * s))
                .stroke(left ? Theme.fail : Theme.hairline, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .pin(CGRect(x: 0, y: 0, width: wide, height: 88 * s))
            CodeLabel(mode == .unwrap ? "unwrap" : "?", color: result == nil ? Theme.secondary : tint, size: mode == .unwrap ? 12.5 : 15, strong: true)
                .frame(width: half * 2, height: 30 * s)
                .inkBox(tint, lit: result != nil)
                .pin(middle, row, .center)
            if let result {
                CodeLabel(result, color: tint, size: 11)
                    .padding(.horizontal, 6)
                    .frame(height: 26 * s)
                    .inkBox(tint, lit: false)
                    .pin(middle - half - 6, row, .trailing)
                    .transition(.opacity)
            }
            if let passed {
                CodeLabel(passed, color: Theme.pass, size: 12.5, strong: true).pin(middle + half + 31 * s, row, .leading).transition(.opacity)
            }
            CodeLabel(mode == .unwrap ? "panic!" : "return Err(…)", color: left ? Theme.fail : Theme.tertiary, size: 12, strong: left)
                .padding(.horizontal, 8)
                .frame(height: 24 * s)
                .inkBox(left ? Theme.fail : Theme.tertiary, lit: left)
                .pin(middle, 63 * s, .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(passed.map { lang.t("the value goes on: \($0)", "o valor segue: \($0)") } ?? (left ? lang.t("the error leaves the function", "o erro sai da função") : result ?? lang.t("no result yet", "nenhum resultado ainda")))
    }
}

/// Uma saída longa, quebrada na largura da coluna.
private struct WrappedOutput: View {
    @Environment(\.textScale) private var scale
    let text: String
    let tint: Color

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(tint)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .overlay { if tint != .clear { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline) } }
    }
}
