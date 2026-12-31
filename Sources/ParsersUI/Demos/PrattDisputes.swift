import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Who gets the operand": three operands between two operators. The binding powers come from the
/// standard table and the grouping, from the chapter's parser. Clicking opens the lab with the
/// expression.
struct PrattDisputes: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav: Navigator?
    @Environment(\.demoRoom) private var room

    var body: some View {
        let cards = [
            (app.t("precedence", "precedência"), "1 + 2 * 3"), (app.t("groups to the left", "associa à esquerda"), "a - b - c"),
            (app.t("groups to the right", "associa à direita"), "2 ^ 3 ^ 2"),
        ]
        let layout = room < 640 ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ForEach(cards, id: \.1) { title, source in
                Dispute(title: title, source: source, grouping: app.engine.pratt(source, operators: .standard).parenthesized ?? source) {
                    app.prattExpression = source
                    // The card promises the result of the standard table, not of the one left in the lab.
                    app.prattOperators = .standard
                    nav?.anchor = "demo-pratt"
                }
            }
        }
    }
}

private struct Dispute: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let source: String
    let grouping: String
    let open: () -> Void

    var body: some View {
        let words = source.split(separator: " ").map(String.init)
        let left = OperatorTable.standard.bindingPower(words[1]) ?? (0, 0)
        let right = OperatorTable.standard.bindingPower(words[3]) ?? (0, 0)
        let leftWins = left.right > right.left
        Button(action: open) {
            VStack(spacing: 10) {
                LabelText(title).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    operand(words[0], isDisputed: false)
                    op(words[1], left: left.left, right: left.right, rightWins: leftWins, isWinner: leftWins)
                    operand(words[2], isDisputed: true)
                        .offset(x: (leftWins ? -4 : 4) * scale)
                    op(words[3], left: right.left, right: right.right, leftWins: !leftWins, isWinner: !leftWins)
                    operand(words[4], isDisputed: false)
                }
                HStack(spacing: 5) {
                    Text("\(max(left.right, right.left)) > \(min(left.right, right.left))").foregroundStyle(TokenPalette.number)
                    Image(systemName: leftWins ? "arrow.left" : "arrow.right").foregroundStyle(TokenPalette.number)
                    Text(grouping).foregroundStyle(Theme.text)
                }
                .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .fixedSize()
                Label(app.t("Open in the lab", "Abrir no laboratório"), systemImage: "arrow.down.circle")
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(Theme.link)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .inset()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(app.t(
            "\(source): \(words[2]) is pulled with \(left.right) from the left and \(right.left) from the right, and the result is \(grouping). Opens the lab.",
            "\(source): o \(words[2]) é puxado com \(left.right) pela esquerda e \(right.left) pela direita, e o resultado é \(grouping). Abre o laboratório."
        ))
    }

    private func operand(_ text: String, isDisputed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5)
        return Text(text)
            .font(.system(size: 15 * scale, weight: .semibold, design: .monospaced))
            .foregroundStyle(Theme.text)
            .frame(width: 28 * scale, height: 28 * scale)
            .background(isDisputed ? TokenPalette.number.opacity(0.24) : Theme.node, in: shape)
            .overlay(shape.strokeBorder(isDisputed ? TokenPalette.number : Theme.edge, lineWidth: isDisputed ? 2 : 1))
    }

    /// The operator with lbp on the left and rbp on the right; the number that wins takes the
    /// operand's color.
    private func op(_ text: String, left: Int, right: Int, leftWins: Bool = false, rightWins: Bool = false, isWinner: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("\(left)").foregroundStyle(leftWins ? TokenPalette.number : Theme.secondary).fontWeight(leftWins ? .bold : .regular)
                Text("\(right)").foregroundStyle(rightWins ? TokenPalette.number : Theme.secondary).fontWeight(rightWins ? .bold : .regular)
            }
            .font(.system(size: 10.5 * scale, design: .monospaced))
            Text(text)
                .font(.system(size: 16 * scale, weight: .bold, design: .monospaced))
                .foregroundStyle(isWinner ? TokenPalette.op : Theme.secondary)
        }
        .frame(width: 44 * scale)
        .padding(.bottom, 12 * scale)
    }
}
