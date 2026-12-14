import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Editar 3 para 30 dentro de g()": a árvore depois da edição, com o caminho recriado em
/// destaque e as subárvores reaproveitadas tracejadas.
struct IncrementalEditDemo: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let edit = app.demos.incrementalEdit
        TreeView(roots: [edit.tree], fresh: edit.rebuiltIDs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(edit.label)
    }
}
