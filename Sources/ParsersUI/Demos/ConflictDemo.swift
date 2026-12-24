import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Conflito shift/reduce": com E + E na pilha e * na entrada, as duas ações valem pela
/// gramática, e cada uma leva a uma árvore.
struct ConflictDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 5, centered: true) {
                Text("\(app.t("Input", "Entrada")) \(Text("1 + 2 * 3").foregroundStyle(Theme.text)). \(app.t("The stack holds", "A pilha contém"))")
                symbol("E", "nt")
                symbol("+", "op")
                symbol("E", "nt")
                Text(app.t("and the next token is", "e o próximo token é"))
                symbol("*", "op")
            }
            .font(.system(size: 11 * scale, design: .monospaced))
            .foregroundStyle(Theme.secondary)

            DashedRule(color: Theme.edge).frame(height: 1)

            DuoPanels {
                ConflictOption(
                    title: app.t("Option A: reduce", "Opção A: reduce"),
                    note: app.t("closes E + E now", "fecha E + E agora"),
                    tree: Self.reduceTree,
                    reading: "(1 + 2) * 3",
                    value: "9",
                    right: false
                )
            } trailing: {
                ConflictOption(
                    title: app.t("Option B: shift", "Opção B: shift"),
                    note: app.t("pushes * and keeps going", "empilha o * e continua"),
                    tree: Self.shiftTree,
                    reading: "1 + (2 * 3)",
                    value: "7",
                    right: true
                )
            }
        }
    }

    private func symbol(_ text: String, _ kind: String) -> some View {
        StackSymbolChip(symbol: text, kind: kind)
    }

    private static func num(_ id: Int, _ v: Int) -> GuideTree { GuideTree(id: id, label: "\(v)", kind: "num") }

    private static let reduceTree = GuideTree(id: 1, label: "*", kind: "op", children: [
        GuideTree(id: 2, label: "+", kind: "op", children: [num(3, 1), num(4, 2)]),
        num(5, 3),
    ])

    private static let shiftTree = GuideTree(id: 1, label: "+", kind: "op", children: [
        num(2, 1),
        GuideTree(id: 3, label: "*", kind: "op", children: [num(4, 2), num(5, 3)]),
    ])
}

private struct ConflictOption: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let note: String
    let tree: GuideTree
    let reading: String
    let value: String
    let right: Bool

    var body: some View {
        VStack(spacing: 10) {
            PanelLabel(title, note: note)
                .frame(maxWidth: .infinity, alignment: .leading)
            TreeView(roots: [tree], name: title)
            HStack(spacing: 6) {
                Text("\(reading) =")
                    .foregroundStyle(Theme.prose)
                Text(value)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.text)
                Text(right ? app.t("right", "certa") : app.t("wrong", "errada"))
                    .font(Theme.label(10, scale: scale))
                    .tracking(Theme.columnTracking)
                    .textCase(.uppercase)
                    .foregroundStyle(right ? Theme.pass : Theme.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .overlay(Capsule().strokeBorder(right ? Theme.pass : Theme.tertiary))
            }
            .font(.system(size: 13 * scale, design: .monospaced))
        }
    }
}
