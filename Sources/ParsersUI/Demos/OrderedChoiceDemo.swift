import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "The order of the alternatives changes the language": the same PEG rule in both orders, applied
/// to `instanceof` or to `in`.
struct OrderedChoiceDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var rule = 0
    @State private var input = OrderedChoice.inputs[0]

    var body: some View {
        let run = OrderedChoice.run(OrderedChoice.rules[rule], on: input)
        VStack(alignment: .leading, spacing: 14) {
            let pickers = room < 620
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(spacing: 22))
            let labeled = room < 420
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 8))
            pickers {
                labeled {
                    LabelText(app.t("rule", "regra"), tracking: 1)
                    Picker(app.t("Rule", "Regra"), selection: $rule) {
                        ForEach(OrderedChoice.rules.indices, id: \.self) { i in
                            Text(OrderedChoice.label(OrderedChoice.rules[i])).tag(i)
                        }
                    }
                }
                labeled {
                    LabelText(app.t("input", "entrada"), tracking: 1)
                    Picker(app.t("Input", "Entrada"), selection: $input) {
                        ForEach(OrderedChoice.inputs, id: \.self) { Text($0).tag($0) }
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            VStack(alignment: .leading, spacing: 3) {
                ForEach(run.attempts, id: \.self) { attempt in
                    AttemptRow(attempt: attempt)
                }
                verdict(leftover: run.leftover)
                    .padding(.top, 6)
            }
            .font(.system(size: 13 * scale, design: .monospaced))
            .frame(minHeight: 70 * scale, alignment: .topLeading)
            .motionSafeAnimation(.easeOut(duration: 0.15), value: run)
        }
    }

    private func verdict(leftover: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text("→")
                .fontWeight(.bold)
                .foregroundStyle(leftover.isEmpty ? Theme.pass : Theme.fail)
                .frame(width: 22 * scale, alignment: .leading)
            Group {
                if leftover.isEmpty {
                    Text(app.t("The entire input was consumed.", "A entrada inteira foi consumida."))
                } else if app.language == .en {
                    Text("\(Text(leftover).foregroundStyle(TokenPalette.number)) was left unmatched. The parser will fail later, far from the cause.")
                } else {
                    Text("Sobrou \(Text(leftover).foregroundStyle(TokenPalette.number)) sem casar. O parser vai falhar mais adiante, longe da causa.")
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct AttemptRow: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let attempt: OrderedChoice.Attempt

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Group {
                switch attempt.outcome {
                case .matched: Text("✓").fontWeight(.bold).foregroundStyle(Theme.pass)
                case .failed: Text("✗").fontWeight(.bold).foregroundStyle(Theme.fail)
                case .skipped: Text("–").foregroundStyle(Theme.tertiary)
                }
            }
            .frame(width: 22 * scale, alignment: .leading)
            Text(attempt.message(for: app.language))
                .foregroundStyle(attempt.outcome == .skipped ? Theme.tertiary : Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
