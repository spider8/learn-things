import LearnCore
import SwiftUI

/// Debaixo do título de um exercício que o aluno só escreveu no outro idioma: o editor mostra o
/// código inicial, e sem esta linha parece que o dele sumiu.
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
