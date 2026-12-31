import LearnCore
import SwiftUI

/// Below the title of an exercise the learner has only written in the other language: the editor
/// shows the starter code, and without this line their code seems to have vanished.
public struct OtherLanguageNote: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    public init() {}

    public var body: some View {
        Label(lang.t("Your code in Portuguese is still saved. Switch the language back to see it.",
                     "O seu código em inglês continua guardado. Volte o idioma para ver."),
              systemImage: "tray.full")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
    }
}
