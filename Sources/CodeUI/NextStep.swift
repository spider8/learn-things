import LearnCore
import CodeCore
import LearnUI
import SwiftUI

/// O botão de seguir adiante depois de resolver ou responder: a leitura do capítulo seguinte, o
/// próximo exercício ou, no último, o primeiro que ainda falta.
struct NextStepButton: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession

    var body: some View {
        if let next = session.nextReading {
            button(lang.t("Next Chapter", "Próximo capítulo"), symbol: "book", help: lang.t("Read \(next.title)", "Ler \(next.title)")) {
                session.app.route = .chapter(next.id)
            }
        } else if let next = session.nextExercise {
            // No fim de um capítulo, o ⌘] vai à leitura do seguinte, que aqui já foi feita.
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
