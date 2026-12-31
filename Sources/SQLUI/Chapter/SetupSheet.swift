import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O script que prepara as tabelas de um capítulo, que o texto chama de setup.
struct SetupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let chapter: Chapter
    let sql: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(lang.t("Setup of chapter \(chapter.num)", "Setup do capítulo \(chapter.num)"))
                Text(chapter.title).font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .semibold))
            }
            Text(lang.t("The app ran this script when it created the store database, in the schema \(chapter.id).",
                        "O app rodou este script ao criar o banco store, no esquema \(chapter.id)."))
                .font(Theme.scaled(13, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            // Os comentários do script só existem em português.
            ScrollView { CodeBlock(code: lang == .en ? SQLText.withoutLineComments(sql) : sql) }
            HStack {
                Spacer()
                Button(lang.t("Close", "Fechar")) { dismiss() }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 760, height: 560)
    }
}
