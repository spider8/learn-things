import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Mesma entrada, duas árvores": a CST da gramática expr / term / factor encolhendo, passo a passo, até a AST.
struct CSTDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State private var source = "(1 + 2) * 3"
    @State private var step = 0
    /// O nó da AST sob o ponteiro.
    @State private var pointed: Int?

    private static let presets = ["(1 + 2) * 3", "1 + 2 * 3", "((7))"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 6) {
                ForEach(Self.presets, id: \.self) { preset in
                    Button(preset) { source = preset; step = 0; pointed = nil }
                        .buttonStyle(ChipStyle(selected: preset == source))
                        .accessibilityAddTraits(preset == source ? .isSelected : [])
                }
            }
            if let concrete = try? app.engine.syntaxTrees(source).cst { trees(TreeCollapse(concrete)) }
        }
    }

    @ViewBuilder
    private func trees(_ collapse: TreeCollapse) -> some View {
        let last = collapse.steps.count - 1
        let current = min(photographed ?? step, last)
        let abstract = collapse.steps[last].tree
        // As duas na escala da mais alta: lado a lado, os nós têm o mesmo tamanho.
        let whole = TreeView.size(of: [[collapse.steps[0].tree]])
        StepperBar(
            index: photographed == nil ? $step : .constant(current), count: last + 1, message: message(collapse, current),
            kind: current == last ? .accept : .other, reserving: collapse.steps.indices.map { message(collapse, $0) }
        )
        .onChange(of: step) { pointed = nil }
        DuoPanels(split: 0.6, stackBelow: 520) {
            PanelLabel(current == 0 ? "CST" : current == last ? "AST" : app.t("On the way", "No caminho"), note: count(collapse.steps[current].tree))
            TreeView(
                roots: [collapse.steps[current].tree], fresh: pointed.map { current == 0 ? collapse.origins[$0] ?? [] : [$0] } ?? [],
                name: app.t("Tree of \(source)", "Árvore de \(source)"), reserving: whole
            )
        } trailing: {
            PanelLabel("AST", note: app.t("point at a node to find it in the other tree", "aponte um nó para achá-lo na outra árvore"))
            TreeView(
                roots: [abstract], fresh: pointed.map { [$0] } ?? [], name: app.t("AST of \(source)", "AST de \(source)"),
                reserving: CGSize(width: 0, height: room < 520 ? 0 : whole.height)
            ) { pointed = $0 }
        }
    }

    private func message(_ collapse: TreeCollapse, _ step: Int) -> String {
        let now = collapse.steps[step].tree
        let gone = step == 0 ? 0 : collapse.steps[step - 1].tree.nodeCount - now.nodeCount
        let left = count(now)
        return switch collapse.steps[step].stage {
        case .concrete: app.t("The whole derivation: one node per rule used and one per token, \(left).", "A derivação inteira: um nó por regra usada e um por token, \(left).")
        case .punctuation: app.t("Out go the \(gone) parentheses: the nesting of the tree already says what they said. \(left) left.", "Saem os \(gone) parênteses: o encaixe da árvore já diz o que eles diziam. Sobram \(left).")
        case .chain(let rule): app.t("Each <code>\(rule)</code> with a single child only passed it along: the child takes its place. \(left) left.", "Cada <code>\(rule)</code> de um filho só apenas o repassava: o filho fica no lugar dele. Sobram \(left).")
        case .operators: app.t("The operator goes up and takes the place of the rule that held it. \(left) left.", "O operador sobe e ocupa o lugar da regra que o continha. Sobram \(left).")
        }
    }

    private func count(_ tree: GuideTree) -> String {
        tree.nodeCount == 1
            ? app.t("1 node", "1 nó")
            : app.t("\(tree.nodeCount) nodes", "\(tree.nodeCount) nós")
    }
}
