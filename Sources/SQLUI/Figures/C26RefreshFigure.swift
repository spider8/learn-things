import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The two `REFRESH`es of `mv_daily_sales`: the lock each one asks for, what happens to the file
/// and what someone arriving midway reads.
struct RefreshFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = RefreshStory.Mode.swap
    @State private var change = RefreshStory.changes[1]

    var body: some View {
        let story = RefreshStory(mode, view: "mv_daily_sales")
        VStack(spacing: 14) {
            PickerRow {
                FigurePicker(label: "REFRESH", selection: $mode, options: [(.swap, "REFRESH"), (.concurrently, "… CONCURRENTLY")])
                NamedPicker(label: lang.t("Sales changed", "Vendas alteradas"), selection: $change, options: RefreshStory.changes.map { ($0, lang.number($0.sales)) })
            }
            FigureSteps(notes: notes, pace: .milliseconds(3200)) { step in
                VStack(spacing: 14) {
                    files(step)
                    LockBoard(script: story.script, step: step, roles: ["A": "refresh", "B": "app"], remarks: remarks(story))
                }
            }
            .id([mode.rawValue, "\(change.sales)"])
        }
    }

    private func remarks(_ story: RefreshStory) -> [Int: String] {
        let new = lang.t("reads the new rows", "lê as linhas novas")
        return mode == .swap ? [2: lang.t("the file changes, and B \(new)", "troca o arquivo, e B \(new)")]
            : [1: lang.t("goes in, and reads the old rows", "entra, e lê as linhas antigas"), 3: new]
    }

    // MARK: The file

    @ViewBuilder private func files(_ step: Int) -> some View {
        SideBySide(minimum: 460, spacing: 18) {
            if mode == .swap {
                file(20_461, cells: step < 2 ? old : [], lit: step < 2, caption: step < 2 ? lang.t("the one that is read", "o que se lê") : lang.t("deleted", "apagado"))
                FlowArrow().opacity(step < 2 ? 0.25 : 1)
                file(21_861, cells: old, lit: step >= 2, caption: step < 2 ? lang.t("being filled, beside it", "enchendo, ao lado") : lang.t("the one that is read", "o que se lê"))
            } else {
                file(20_461, cells: patched(committed: step >= 2), lit: true, caption: step < 2 ? lang.t("the difference goes in here", "a diferença entra aqui") : lang.t("same file, \(lang.number(change.pages)) pages", "mesmo arquivo, \(lang.number(change.pages)) páginas"))
            }
        }
        HStack(spacing: 14) {
            FigureKey(swatch: .fill(TokenPalette.type.opacity(PageField.live)), text: lang.t("live rows", "linhas vivas"))
            if mode == .concurrently, step < 2 {
                FigureKey(swatch: .outline(TokenPalette.type.opacity(0.7)), text: lang.t("new, before the COMMIT", "novas, antes do COMMIT"))
            } else {
                let dead = mode == .swap ? "0" : lang.number(change.rows)
                FigureKey(swatch: .fill(Theme.tertiary.opacity(0.45)), text: lang.t("dead rows: \(dead)", "linhas mortas: \(dead)"))
            }
        }
    }

    private var old: [PageField.Cell] { Array(repeating: .init(live: 1), count: RefreshStory.pages) }

    /// The dead ones spread evenly over the old pages, with a minimum that still shows; the new
    /// ones go to the end.
    private func patched(committed: Bool) -> [PageField.Cell] {
        let dead = committed ? max(0.14, Double(change.rows) / Double(RefreshStory.rows)) : 0
        return Array(repeating: .init(live: 1 - dead, dead: dead), count: RefreshStory.pages)
            + Array(repeating: .init(live: committed ? 1 : 0), count: change.pages - RefreshStory.pages)
    }

    private func file(_ node: Int, cells: [PageField.Cell], lit: Bool, caption: String) -> some View {
        VStack(spacing: 5) {
            Text(verbatim: "relfilenode \(node)").font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(lit ? Theme.text : Theme.secondary)
            PageField(cells: cells, once: mode == .swap ? RefreshStory.pages : RefreshStory.changes[2].pages, columns: mode == .swap ? 16 : 25, tint: TokenPalette.type)
            FigureNote(caption, color: lit ? Theme.text : Theme.secondary, lines: .center)
        }
        .accessibilityElement(children: .combine)
    }

    private var notes: [String] {
        let rows = lang.number(RefreshStory.rows), changed = lang.number(change.rows)
        if mode == .swap {
            return [
                lang.t("The query runs again and all \(rows) rows go into a **new** file. The lock is `ACCESS EXCLUSIVE`, because the file being read is about to change.",
                       "A consulta roda de novo e as \(rows) linhas vão todas para um arquivo **novo**. A trava é `ACCESS EXCLUSIVE`, porque o arquivo que se lê vai mudar."),
                lang.t("A plain `SELECT` does not go with that lock. B stops, and so does every other screen that reads this view.",
                       "Um `SELECT` comum não convive com essa trava. B para, e para também toda outra tela que lê esta view."),
                lang.t("The `COMMIT` swaps the file and lets B in. No dead row is left. Change the number of sales: the work is the same for 100 or 80,000.",
                       "O `COMMIT` troca o arquivo e deixa B entrar. Não sobra linha morta. Mude o número de vendas: o trabalho é o mesmo para 100 ou 80.000."),
            ]
        }
        return [
            lang.t("The result goes into a temporary table, is compared with the \(rows) rows of the view, and only the difference is written: \(changed) deleted and \(changed) inserted. The lock is `EXCLUSIVE`.",
                   "O resultado vai para uma tabela temporária, é comparado com as \(rows) linhas da view, e só a diferença é gravada: \(changed) apagadas e \(changed) inseridas. A trava é `EXCLUSIVE`."),
            lang.t("`EXCLUSIVE` goes with a read. B gets in at once and sees the old rows, which hold until the `COMMIT` retires them.",
                   "`EXCLUSIVE` convive com uma leitura. B entra na hora e vê as linhas antigas, que continuam ali até o `COMMIT` as aposentar."),
            lang.t("The `COMMIT` makes the new versions count. The \(changed) old ones stay in the file dead, until a `VACUUM`.",
                   "O `COMMIT` faz valer as versões novas. As \(changed) antigas ficam no arquivo, mortas, até um `VACUUM`."),
            change.rows == RefreshStory.rows
                ? lang.t("Everything changed, and the file almost doubled. Here this mode took more than twice the time of the other, only to not stop B.",
                         "Tudo mudou, e o arquivo quase dobrou. Aqui este modo levou mais que o dobro do tempo do outro, só para não parar B.")
                : lang.t("The view was never closed. Here this mode took about twice the time of the other: it is not faster, it only stays out of the way.",
                         "A view nunca ficou fechada. Aqui este modo levou cerca do dobro do tempo do outro: ele não é mais rápido, só não atrapalha."),
        ]
    }
}
