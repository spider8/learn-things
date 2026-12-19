import LearnCore
import LearnUI
import SwiftUI
import PieceCore
import TCPCore

extension CheckpointSession {
    /// The Checkpoint menu while a checkpoint is open. Outside a checkpoint the app disables it,
    /// letting ⌘↩ pass through to Pocket Network and Sender.
    var menu: MenuContent {
        let language = app.language
        return MenuContent(title: "Checkpoint", items: [
            .init(language.t("Run Tests", "Testar"), shortcut: .run) { self.runTests() },
            .init(language.t("Reset Starter Code…", "Restaurar o código inicial…"), enabled: canReset, startsGroup: true) { self.requestReset() },
            .init(language.t("Show Solution", "Mostrar a solução")) { self.requestSolution() },
            .init(language.t("View in Network", "Ver na rede")) { self.openInNetwork() },
            .init(language.t("Previous Checkpoint", "Checkpoint anterior"), shortcut: .previous, enabled: previousCheckpoint != nil, startsGroup: true) { self.showPreviousCheckpoint() },
            .init(language.t("Next Checkpoint", "Próximo checkpoint"), shortcut: .next, enabled: nextCheckpoint != nil) { self.showNextCheckpoint() },
        ])
    }
}
