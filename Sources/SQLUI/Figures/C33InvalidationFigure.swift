import LearnCore
import LearnUI
import SwiftUI

/// The notice that the catalog changed: it stays in A's pocket until the end, goes through the
/// queue and is read by whoever takes the lock.
struct InvalidationFigure: View {
    enum Ending: CaseIterable { case commit, rollback, idle }

    @Environment(\.appLanguage) private var lang
    @State private var ending = Ending.commit

    var body: some View {
        let story = story
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How it ends", "Como termina"), selection: $ending, options: [
                (.commit, "COMMIT"), (.rollback, "ROLLBACK"), (.idle, lang.t("C sleeps for hours", "C dorme por horas")),
            ])
            LanePlayer(lanes: ["A", "B", lang.t("queue", "fila"), "C"], events: story.map(\.0), notes: story.map(\.1)).id(ending)
        }
    }

    private var story: [(LaneEvent, String)] {
        var events: [(LaneEvent, String)] = [
            (.note(1, at: 1, "SELECT … account", detail: "ACCESS SHARE"),
             lang.t("B is reading `account`. In its memory there's a copy of the definition, with 3 columns, and the lock guarantees it won't change in the middle.",
                    "B está lendo `account`. Na memória dele há uma cópia da definição, com 3 colunas, e o lock garante que ela não muda no meio.")),
            (.note(2, at: 0, "ALTER TABLE", detail: lang.t("waits for B", "espera B"), tint: Theme.warn),
             lang.t("A wants to add a column and asks for `ACCESS EXCLUSIVE`. It waits until B's transaction ends.", "A quer acrescentar uma coluna e pede `ACCESS EXCLUSIVE`. Ele espera a transação de B acabar.")),
            (.note(3, at: 0, lang.t("4 columns", "4 colunas"), detail: lang.t("notice in the pocket", "aviso no bolso"), tint: TokenPalette.type),
             lang.t("B finished. A writes the row in `pg_attribute` and keeps the notice **to itself**, because nobody else can see the change yet.",
                    "B terminou. A grava a linha em `pg_attribute` e guarda o aviso **consigo**, porque ninguém mais pode ver a mudança ainda.")),
        ]
        if ending == .rollback {
            return events + [
                (.note(4, at: 0, "ROLLBACK", detail: lang.t("notice thrown away", "aviso jogado fora"), tint: Theme.fail),
                 lang.t("The row in the catalog stopped being valid, and the notice is thrown away. Nothing goes to the queue.", "A linha do catálogo deixou de valer, e o aviso é jogado fora. Nada vai para a fila.")),
                (.note(5, at: 1, "SELECT … account", detail: lang.t("3 columns", "3 colunas"), tint: Theme.pass),
                 lang.t("B goes on with the copy it had, and it's right. The change never existed for it.", "B segue com a cópia que tinha, e ela está certa. Para ele, a mudança nunca existiu.")),
            ]
        }
        events += [
            (.message(4, from: 0, to: 2, "COMMIT", detail: lang.t("account changed", "account mudou"), tint: TokenPalette.type),
             lang.t("Only at `COMMIT` does the notice go to the queue in shared memory. The lock is released **after** that.", "Só no `COMMIT` o aviso vai para a fila, na memória compartilhada. O lock é solto **depois** disso.")),
            (.message(5, from: 2, to: 1, lang.t("reads the notice", "lê o aviso"), detail: lang.t("copy dropped", "cópia descartada"), tint: TokenPalette.type),
             lang.t("B queries again. It takes the lock, reads the queue **before** using the table and drops its copy.", "B consulta de novo. Ele pega o lock, lê a fila **antes** de usar a tabela e descarta a cópia.")),
            (.note(6, at: 1, "SELECT … account", detail: lang.t("4 columns", "4 colunas"), tint: Theme.pass),
             lang.t("B reads the catalog again and builds the new definition, with 4 columns. No query ran with the old one after the change.", "B relê o catálogo e monta a definição nova, com 4 colunas. Nenhuma consulta rodou com a velha depois da mudança.")),
        ]
        events.append(ending == .idle
            ? (.message(7, from: 2, to: 3, lang.t("too far behind", "atrasado demais"), detail: lang.t("drops everything", "descarta tudo"), tint: Theme.warn),
               lang.t("While C slept, the circular queue went all the way around, and the notices it hadn't read were overwritten. It receives a reset and drops **the whole cache**.",
                      "Enquanto C dormia, a fila circular deu a volta, e os avisos que ele não leu foram sobrescritos. Ele recebe um reset e descarta **o cache inteiro**."))
            : (.message(7, from: 2, to: 3, lang.t("reads it later", "lê mais tarde"), tint: TokenPalette.type),
               lang.t("C was idle and still had the old copy. That does no harm: it will read the notice before it touches any table.", "C estava ocioso e ainda tinha a cópia velha. Isso não faz mal: ele vai ler o aviso antes de tocar em qualquer tabela.")))
        return events
    }
}
