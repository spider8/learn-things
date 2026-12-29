import EditorCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Visão geral: as dezesseis peças em quatro partes, quais já são suas, e por onde seguir.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 20) {
                    continueCard
                    PieceMap(app.t("Your editor", "O seu editor"), app: app, selection: Bindable(app).mapPiece)
                    StatusLegend()
                    shortcuts
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .heroUnderToolbar()
    }

    private var hero: some View {
        PieceHero(app, tagline: app.t(
            "A Vim-like editor, from the text buffer up. You write the pieces in TypeScript, and the tests compare your editor with what the real Vim does.",
            "Um editor como o Vim, a partir do buffer de texto. Você escreve as peças em TypeScript, e os testes comparam o seu editor com o que o Vim de verdade faz."
        ))
    }

    private var continueCard: some View {
        ResumeCards(app) {
            ShortcutCard(
                course: .editor,
                symbol: "checkmark.seal.fill",
                title: app.t("The editor is yours", "O editor é seu"),
                text: app.t(
                    "All \(app.allCheckpoints.count) pieces passed every test. Turn on My pieces in the Pocket Editor and export the page.",
                    "As \(app.allCheckpoints.count) peças passaram em todos os testes. Ligue Minhas peças no Editor de bolso e exporte a página."
                ),
                prominent: true
            ) {
                app.lab.myPieces = true
                app.route = .pocket
            }
        }
    }

    private var shortcuts: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                partCard(.text)
                partCard(.keys)
            }
            GridRow {
                partCard(.grammar)
                partCard(.history)
            }
            GridRow {
                ShortcutCard(
                    course: .editor,
                    symbol: "character.cursor.ibeam",
                    title: app.t("Pocket Editor", "Editor de bolso"),
                    text: app.t(
                        "Type in the editor the pieces make, and watch the buffer, the register and the undo stack change with each key.",
                        "Digite no editor que as peças fazem, e veja o buffer, o registrador e a pilha do desfazer mudarem a cada tecla."
                    )
                ) { app.route = .pocket }
                .gridCellColumns(2)
            }
        }
    }

    private func partCard(_ part: EditorPart) -> some View {
        PartCard(app, part: app.parts[part.number - 1], number: part.number, symbol: part.symbol, text: Self.summary(part, app.language))
    }

    static func summary(_ part: EditorPart, _ language: AppLanguage) -> String {
        switch part {
        case .text: language.t("Three ways to keep text that changes in the middle: lines, a gap buffer and a piece table, and the index that finds each line.",
                               "Três jeitos de guardar um texto que muda no meio: linhas, gap buffer e piece table, e o índice que acha cada linha.")
        case .keys: language.t("From a key on the keyboard to a cursor that moves like Vim's, Insert mode, and the screen that scrolls after it.",
                               "Da tecla no teclado a um cursor que anda como o do Vim, o modo Inserção, e a tela que rola atrás dele.")
        case .grammar: language.t("Words, f and t, the command reader, ranges, d c y p and text objects: N operators times M motions.",
                                  "Palavras, f e t, o leitor de comandos, trechos, d c y p e objetos de texto: N operadores vezes M movimentos.")
        case .history: language.t("u and Ctrl-R over a stack of changes, and the dot that repeats the last one.",
                                  "u e Ctrl-R sobre uma pilha de mudanças, e o ponto que repete a última.")
        }
    }
}

/// O inspector da Visão geral: a peça escolhida no mapa.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let piece = app.checkpoint(id: app.mapPiece)
        PieceInspector(app, piece: piece, lab: PieceAction(title: app.t("Open Pocket Editor", "Abrir o Editor de bolso"), symbol: "character.cursor.ibeam") {
            if let piece, app.status(piece).isMine { app.lab.myPieces = true }
            app.route = .pocket
        })
    }
}
