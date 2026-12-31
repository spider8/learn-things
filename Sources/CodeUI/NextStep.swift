import LearnCore
import CodeCore
import LearnUI
import SwiftUI

/// The button to move on after solving or answering: the next chapter's reading, the next exercise
/// or, on the last one, the first one still left.
struct NextStepButton: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession

    var body: some View {
        if let next = session.nextReading {
            button(lang.t("Next Chapter", "Próximo capítulo"), symbol: "book", help: lang.t("Read \(next.title)", "Ler \(next.title)")) {
                session.app.route = .chapter(next.id)
            }
        } else if let next = session.nextExercise {
            // At the end of a chapter, ⌘] goes to the next one's reading, which here has already been done.
            let keys = next.chapter == session.exercise.chapter ? " (⌘])" : ""
            button(lang.t("Next Exercise", "Próximo exercício"), symbol: "arrow.right",
                   help: lang.t("Open \(next.title)", "Abrir \(next.title)") + keys) { session.showNext() }
        } else if let pending = session.pendingExercise {
            button(lang.t("Go to Next Unsolved", "Ir ao próximo pendente"), symbol: "arrow.uturn.left",
                   help: lang.t("Open \(pending.title)", "Abrir \(pending.title)")) { session.app.route = .exercise(pending.id) }
        }
    }

    private func button(_ title: String, symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }
            .buttonStyle(.borderedProminent)
            .help(help)
    }
}
