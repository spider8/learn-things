import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Entradas e saídas de um exercício. A saída que é uma S-expressão abre a árvore embaixo da linha.
struct ExampleTable: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let examples: [ExerciseExample]
    /// A linha com a árvore à mostra.
    @State var open: Int?
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line {
                LabelText(app.t("input", "entrada"), tracking: Theme.columnTracking)
            } output: {
                LabelText(app.t("returns", "devolve"), tracking: Theme.columnTracking)
            }
            ForEach(Array(examples.enumerated()), id: \.offset) { i, example in
                Divider().overlay(Theme.hairline)
                if let tree = example.tree {
                    Button { open = open == i ? nil : i } label: { row(example, isOpen: open == i) }
                        .buttonStyle(.plain)
                        .help(open == i ? app.t("Hide the tree", "Esconder a árvore") : app.t("Show the tree", "Ver a árvore"))
                        .accessibilityHint(app.t("Shows this value as a tree", "Mostra este valor como árvore"))
                    if open == i {
                        TreeView(roots: [tree], name: app.t("Tree of \(example.input)", "Árvore de \(example.input)"))
                            .padding([.horizontal, .bottom], 10)
                    }
                } else {
                    row(example, isOpen: nil)
                }
            }
        }
        .card()
        // Sem o mínimo zero, a coluna da entrada crescia com a medida, e a medida com ela. Com a barra de rolagem sempre à
        // mostra, a do painel aparecia e sumia nessa conta, e o app travava.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.2), value: open)
    }

    /// - isOpen: nil quando a saída não tem árvore.
    private func row(_ example: ExerciseExample, isOpen: Bool?) -> some View {
        line {
            if example.input.isEmpty {
                Text(app.t("empty", "vazio")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
            } else {
                Text(example.input).font(.system(size: 12 * scale, design: .monospaced)).foregroundStyle(Theme.text)
            }
        } output: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(CodePalette.attributed(example.output, spans: Highlighter.value(example.output), size: 12 * scale)).frame(maxWidth: .infinity, alignment: .leading)
                    if let isOpen {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10 * scale, weight: .semibold))
                            .foregroundStyle(Theme.link)
                            .rotationEffect(.degrees(isOpen ? 90 : 0))
                            .accessibilityHidden(true)
                    }
                }
                if let note = example.note {
                    Text(note).font(.system(size: 11 * scale)).foregroundStyle(Theme.secondary)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func line(@ViewBuilder _ input: () -> some View, @ViewBuilder output: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            input().frame(width: inputWidth, alignment: .leading)
            output().frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
    }

    /// A da maior entrada, sem passar de quatro décimos da tabela.
    private var inputWidth: CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize: 12 * scale, weight: .regular)
        let longest = examples.map { FlexColumns.longestWord($0.input.replacing(" ", with: "_"), font: font) }.max() ?? 0
        return min(max(longest, 58 * scale), max(width * 0.4, 58 * scale))
    }
}
