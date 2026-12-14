import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Mesma entrada, duas árvores": a CST da gramática expr / term / factor ao lado da AST.
struct CSTDemo: View {
    @Environment(CourseModel.self) private var app
    @State private var source = "(1 + 2) * 3"

    private static let presets = ["(1 + 2) * 3", "1 + 2 * 3", "((7))"]

    var body: some View {
        let trees = try? app.engine.syntaxTrees(source)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                ForEach(Self.presets, id: \.self) { preset in
                    Button(preset) { source = preset }
                        .buttonStyle(ChipStyle(selected: preset == source))
                        .accessibilityAddTraits(preset == source ? .isSelected : [])
                }
            }
            DuoPanels(split: 0.6) {
                PanelLabel("CST", note: trees.map { count($0.cst) })
                TreeView(roots: trees.map { [$0.cst] } ?? [])
                    .accessibilityLabel(app.t("CST of \(source)", "CST de \(source)"))
            } trailing: {
                PanelLabel("AST", note: trees.map { count($0.ast) })
                TreeView(roots: trees.map { [$0.ast] } ?? [])
                    .accessibilityLabel(app.t("AST of \(source)", "AST de \(source)"))
            }
        }
    }

    private func count(_ tree: GuideTree) -> String {
        tree.nodeCount == 1
            ? app.t("1 node", "1 nó")
            : app.t("\(tree.nodeCount) nodes", "\(tree.nodeCount) nós")
    }
}
