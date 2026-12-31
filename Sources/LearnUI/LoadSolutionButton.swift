import LearnCore
import SwiftUI

/// "Load into Editor", on the solution sheet. It asks before replacing code the learner wrote, like
/// Restore, and it isn't the default button: Return replaces nothing.
public struct LoadSolutionButton: View {
    @Environment(\.appLanguage) private var lang
    @State private var confirming = false
    let replacesWork: Bool
    let load: () -> Void

    /// `load` replaces the code and closes the sheet.
    public init(code: String, starter: String, solution: String, load: @escaping () -> Void) {
        replacesWork = Self.replacesWork(code: code, starter: starter, solution: solution)
        self.load = load
    }

    /// The editor has work of the learner's: not the starter code, not the solution itself, and not nothing.
    static func replacesWork(code: String, starter: String, solution: String) -> Bool {
        code != starter && code != solution && !code.allSatisfy(\.isWhitespace)
    }

    public var body: some View {
        Button(lang.t("Load into Editor", "Carregar no editor")) {
            if replacesWork { confirming = true } else { load() }
        }
        .help(lang.t("Replaces your code with the solution", "Troca o seu código pela solução"))
        .confirmationDialog(lang.t("Replace your code with the solution?", "Trocar o seu código pela solução?"), isPresented: $confirming) {
            Button(lang.t("Replace", "Trocar"), role: .destructive, action: load)
            Button(lang.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(lang.t("What you wrote in the editor is replaced by the reference solution.",
                        "O que você escreveu no editor dá lugar à solução de referência."))
        }
    }
}
