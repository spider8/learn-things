import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// Addition in recursive descent written three ways, with the call stack: the literal translation,
/// which never gets past the first token, the loop, and the inverted rule, which ends with a
/// different result.
struct LeftRecursionFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State var flipped = false
    @State var difference = false

    var body: some View {
        let tokens = difference ? ["8", "-", "3", "-", "2"] : ["1", "+", "2", "+", "3"]
        let literal = LeftRecursion.trace(.literal, tokens), other = LeftRecursion.trace(flipped ? .flipped : .loop, tokens)
        VStack(alignment: .leading, spacing: 16) {
            FlowLayout(spacing: 6, centered: true) {
                ForEach([false, true], id: \.self) { minus in
                    Button(minus ? "8 - 3 - 2" : "1 + 2 + 3") { difference = minus }.buttonStyle(ChipStyle(selected: minus == difference))
                }
                Toggle(app.t("Flip the rule: T + E", "Inverter a regra: T + E"), isOn: $flipped)
                    .toggleStyle(.checkbox)
                    .controlSize(.demo(scale))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .padding(.leading, 8)
            }
            DemoSteps((0..<literal.count).map { StepText(message(literal, other, $0, tokens), $0 == literal.count - 1 ? .error : .other) }) { step in
                Columns(stacked: room < 560) {
                    side(
                        app.t("As the rule is written", "Como a regra está escrita"), difference ? "E → E - T | T" : "E → E + T | T",
                        literal[step], tokens, bad: true
                    )
                    side(
                        flipped ? app.t("With the rule flipped", "Com a regra invertida") : app.t("With a loop", "Com um laço"),
                        flipped ? (difference ? "E → T - E | T" : "E → T + E | T") : (difference ? "E → T { - T }" : "E → T { + T }"),
                        other[min(step, other.count - 1)], tokens, bad: false
                    )
                }
            }
            .id("\(flipped)\(difference)")
        }
    }

    private func side(_ title: String, _ rule: String, _ step: LeftRecursion.Step, _ tokens: [String], bad: Bool) -> some View {
        DemoPanel {
            PanelLabel(title)
            Text(rule).font(.system(size: 13 * min(scale, 1.4), weight: .medium, design: .monospaced)).foregroundStyle(Theme.text)
            FlowLayout(spacing: 6) {
                ForEach(Array(tokens.enumerated()), id: \.offset) { i, token in
                    SymbolChip(text: token, kind: SymbolKind.of(Int(token) == nil ? token : "num"), strong: i == step.position)
                        .opacity(i < step.position ? 0.4 : 1)
                }
            }
            CallTower(frames: step.frames, slots: bad || room >= 560 ? LeftRecursion.limit : 3, overflow: step.kind == .overflow, bad: bad)
            Text(result(step, tokens) ?? " ")
                .font(.system(size: 14 * min(scale, 1.4), weight: .semibold, design: .monospaced))
                .foregroundStyle(step.kind == .overflow ? Theme.fail : Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
    }

    private func result(_ step: LeftRecursion.Step, _ tokens: [String]) -> String? {
        switch step.kind {
        case .overflow: "Maximum call stack size exceeded"
        case .done: "\(step.result!) = \(LeftRecursion.value(flipped ? .flipped : .loop, tokens)!)"
        default: nil
        }
    }

    private func message(_ literal: [LeftRecursion.Step], _ other: [LeftRecursion.Step], _ step: Int, _ tokens: [String]) -> String {
        let left = switch literal[step].kind {
        case .overflow: app.t(
            "The drawing stops at \(LeftRecursion.limit) calls; JavaScript takes around ten thousand and dies the same way, without having read a token.",
            "O desenho para em \(LeftRecursion.limit) chamadas; o JavaScript aguenta umas dez mil e morre do mesmo jeito, sem ter lido um token.")
        default: step == 0
            ? app.t("In both versions, <code>expr</code> is called with the cursor on <code>\(tokens[0])</code>.", "Nas duas versões, <code>expr</code> é chamada com o cursor em <code>\(tokens[0])</code>.")
            : app.t("As the rule is written, <code>expr</code> calls <code>expr</code> again, and the cursor hasn’t moved.", "Com a regra como está, <code>expr</code> chama <code>expr</code> de novo, e o cursor não saiu do lugar.")
        }
        guard step > 0, step < other.count else { return left }
        let now = other[step], frame = now.frames.last?.left ?? ""
        let who = flipped ? app.t("With the rule flipped, ", "Com a regra invertida, ") : app.t("In the loop, ", "No laço, ")
        let right = switch now.kind {
        case .read: app.t("it read <code>\(frame)</code>.", "ela leu <code>\(frame)</code>.")
        case .combine: app.t("<code>left</code> is now <code>\(frame)</code>.", "<code>left</code> agora é <code>\(frame)</code>.")
        case .call: app.t("the new call starts two tokens further on.", "a chamada nova começa dois tokens adiante.")
        case .giveBack: app.t("a call returns <code>\(now.result ?? "")</code>.", "uma chamada devolve <code>\(now.result ?? "")</code>.")
        case .done: app.t("it’s over.", "acabou.")
        case .overflow: ""
        }
        return left + " " + who + right
    }
}

/// The call stack growing upward, one slab per call.
private struct CallTower: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let frames: [LeftRecursion.Frame]
    let slots: Int
    let overflow: Bool
    let bad: Bool

    var body: some View {
        let height = 17 * min(scale, 1.4)
        VStack(spacing: 3) {
            Spacer(minLength: 0)
            ForEach(frames.reversed()) { frame in
                let color = overflow ? Theme.fail : bad ? TokenPalette.op : Theme.link
                HStack(spacing: 8) {
                    Text("expr()").foregroundStyle(Theme.text)
                    Text(app.t("from token \(frame.at)", "desde o token \(frame.at)")).foregroundStyle(Theme.secondary)
                    Spacer(minLength: 0)
                    if let left = frame.left { Text(left).foregroundStyle(Theme.text) }
                }
                .font(.system(size: 11 * min(scale, 1.4), weight: .medium, design: .monospaced))
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(height: height)
                .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(color.opacity(0.7)))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(height: CGFloat(slots) * (height + 3), alignment: .bottom)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { Rectangle().fill(overflow ? Theme.fail : Theme.hairline).frame(height: overflow ? 2 : 1).offset(y: -3) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("\(app.language.many(frames.count, "call", "calls", "chamada", "chamadas")) on the stack", "\(app.language.many(frames.count, "call", "calls", "chamada", "chamadas")) na pilha"))
    }
}
