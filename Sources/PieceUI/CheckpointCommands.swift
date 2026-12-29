import LearnCore
import LearnUI
import PieceCore
import SwiftUI

extension CheckpointSession {
    /// The Checkpoint menu while a checkpoint is open. Outside a checkpoint the app disables it,
    /// letting ⌘↩ pass through to the course's other screens.
    package var menu: MenuContent {
        let language = app.language
        var items: [MenuContent.Item] = [
            .init(language.t("Run Tests", "Testar"), shortcut: .run) { self.runTests() },
            .init(language.t("Restore Starter Code…", "Restaurar o código inicial…"), enabled: canReset, startsGroup: true) { self.requestReset() },
            .init(language.t("Show Solution", "Mostrar a solução")) { self.requestSolution() },
        ]
        if let action = extraAction {
            items.append(.init(action.menuTitle, action: action.perform))
        }
        items += CourseSteps.menuItems(CourseSteps(app.path, at: Checkpoint.route(checkpoint.id)), language) { self.app.open(step: $0) }
        return MenuContent(title: "Checkpoint", items: items)
    }
}
