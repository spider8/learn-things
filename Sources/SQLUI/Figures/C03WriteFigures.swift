import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 3: gravar, mudar e apagar.
enum C03WriteFigures: String, FigureGroup {
    case doubleMatch = "update-from-double-match"
    case upsertRace = "upsert-race"
    case merge = "merge-match"
    case emptying = "delete-vs-truncate"
    case snapshot = "cte-one-snapshot"

    var body: some View {
        switch self {
        case .doubleMatch: DoubleMatchFigure()
        case .upsertRace: UpsertRaceFigure()
        case .merge: MergeMatchFigure()
        case .emptying: EmptyingFigure()
        case .snapshot: OneSnapshotFigure()
        }
    }
}

/// Uma linha do catálogo e duas da origem: o que cada comando faz com a segunda.
private struct DoubleMatchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var command = DoubleMatchSketch.Command.updateFrom
    @State private var promoFirst = true

    var body: some View {
        let sketch = DoubleMatchSketch(command, promoFirst: promoFirst), moments = sketch.moments
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu(lang.t("Command", "Comando"), selection: $command, options: [
                    (.updateFrom, "UPDATE … FROM"), (.subquery, lang.t("SET = (subquery)", "SET = (subconsulta)")), (.merge, "MERGE"), (.aggregated, "UPDATE … FROM (min)"),
                ])
                FigureMenu(lang.t("First row of the source", "Primeira linha da origem"), selection: $promoFirst, options: [(true, "promo"), (false, "fornecedor")])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureSteps(notes: moments.map { note(sketch, $0) }, pace: .milliseconds(2600)) { step in
                let now = moments[step], last = step == moments.count - 1
                VStack(spacing: 14) {
                    SideBySide(minimum: 600, spacing: 18, alignment: .center) {
                        LiveSQL(sketch.sql.joined(separator: "\n"), reserving: DoubleMatchSketch.Command.allCases.map { DoubleMatchSketch($0, promoFirst: true).sql.joined(separator: "\n") })
                        HStack(alignment: .center, spacing: 10) {
                            source(sketch, now)
                            FigureArrow().opacity(now.act == .start ? 0.3 : 1)
                            target(now)
                        }
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        outcome(true)
                        outcome(false)
                    }
                    .opacity(last ? 1 : 0)
                    .accessibilityHidden(!last)
                }
            }
            .id("\(command) \(promoFirst)")
        }
    }

    private func source(_ sketch: DoubleMatchSketch, _ now: DoubleMatchSketch.Moment) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle("reajuste", color: RowInk.right, mono: true)
            ForEach(Array(sketch.source.enumerated()), id: \.element.id) { i, row in
                let read = now.reading == i, bad = read && (now.act == .ignored || now.act == .failed)
                let look: RowLook = read ? .lit : (now.reading ?? (now.act == .start ? -1 : 2)) > i ? .faded : .idle
                HStack(spacing: 3) {
                    ValueBox(text: "4", tint: RowInk.key, look: look == .lit ? .idle : look, width: 26, height: 28, size: 13)
                    ValueBox(text: row.price, tint: bad ? RowInk.dropped : RowInk.right, look: look, width: 66, height: 28, size: 13)
                    ValueBox(text: row.origin, tint: Theme.tertiary, look: look == .lit ? .idle : look, width: 88, height: 28, size: 12)
                }
            }
        }
    }

    private func target(_ now: DoubleMatchSketch.Moment) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle("catalogo", color: RowInk.left, mono: true)
            HStack(spacing: 3) {
                ValueBox(text: "4", tint: RowInk.key, width: 26, height: 28, size: 13)
                ValueBox(text: now.price, tint: now.act == .failed ? RowInk.dropped : now.act == .wrote ? RowInk.kept : RowInk.left, look: now.act == .wrote ? .lit : .idle, width: 66, height: 28, size: 13)
            }
        }
    }

    /// O preço no fim, com a origem em cada ordem.
    private func outcome(_ first: Bool) -> some View {
        let sketch = DoubleMatchSketch(command, promoFirst: first)
        return FigureCount(value: sketch.fails ? "21000" : sketch.moments.last!.price, label: first ? lang.t("promo first", "promo primeiro") : lang.t("fornecedor first", "fornecedor primeiro"), tint: sketch.fails ? RowInk.dropped : command == .updateFrom ? RowInk.work : RowInk.kept, lit: first == promoFirst, minimum: 140)
    }

    private func note(_ sketch: DoubleMatchSketch, _ now: DoubleMatchSketch.Moment) -> String {
        let row = now.reading.map { sketch.source[$0] }
        switch now.act {
        case .start:
            return lang.t("Row 4 of the catalog matches **two** rows of the source. The executor reads them in the order they sit in the file.", "A linha 4 do catálogo casa com **duas** linhas da origem. O executor as lê na ordem em que estão no arquivo.")
        case .wrote:
            guard let row else { return lang.t("Only one row is left to join, and the result is the same in both orders. **The rule is yours**, not the file's.", "Só sobrou uma linha para juntar, e o resultado é o mesmo nas duas ordens. **Quem escolheu a regra foi você**, e não o arquivo.") }
            return lang.t("The first one matches, and the command writes \(row.price).", "A primeira casa, e o comando grava \(row.price).")
        case .ignored:
            return lang.t("The second one matches too, but this command has already changed the row: it is **skipped without a warning**.", "A segunda também casa, mas este comando já mudou a linha: ela é **pulada sem aviso**.")
        case .kept:
            return lang.t("The subquery returns the first row. Its value waits: a scalar subquery has to end with one row at most.", "A subconsulta devolve a primeira linha. O valor espera: uma subconsulta escalar precisa terminar com uma linha no máximo.")
        case .grouped:
            return now.reading == 0
                ? lang.t("The `GROUP BY` reads the first row and keeps \(row!.price) as the smallest so far.", "O `GROUP BY` lê a primeira linha e guarda \(row!.price) como o menor até aqui.")
                : lang.t("It reads the second one, in the same group. The smallest is \(sketch.cheapest).", "Ele lê a segunda, do mesmo grupo. O menor é \(sketch.cheapest).")
        case .failed:
            return sketch.command == .merge
                ? lang.t("The second one matches the same row: `MERGE` stops with **21000**, and what it had written is undone.", "A segunda casa com a mesma linha: o `MERGE` para com **21000**, e o que ele tinha gravado é desfeito.")
                : lang.t("A second row arrives where only one fits: the command stops with **21000** and writes nothing.", "Chega uma segunda linha onde só cabe uma: o comando para com **21000** e não grava nada.")
        }
    }
}

/// Duas visitas ao mesmo tempo, em raias: a sessão A, a tabela e a sessão B.
private struct UpsertRaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = UpsertRaceSketch.Mode.selectInsert

    var body: some View {
        let sketch = UpsertRaceSketch(mode), story = story(sketch)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How each visit writes", "Como cada visita grava"), selection: $mode, options: [
                (.selectInsert, lang.t("SELECT, then INSERT", "SELECT, depois INSERT")), (.selectUpdate, lang.t("SELECT, then UPDATE", "SELECT, depois UPDATE")), (.onConflict, "ON CONFLICT"),
            ])
            LanePlayer(lanes: [lang.t("Session A", "Sessão A"), "visita", lang.t("Session B", "Sessão B")], events: story.events, notes: story.notes, stops: story.stops)
                .id(mode)
        }
    }

    private func story(_ sketch: UpsertRaceSketch) -> (events: [LaneEvent], notes: [String], stops: [Int]) {
        var events: [LaneEvent] = [], stops: [Int] = []
        let tints = [RowInk.left, RowInk.right]
        for act in sketch.acts {
            let lane = act.session * 2, tint = tints[act.session]
            events.append(.message(events.count, from: lane, to: 1, title(act), detail: detail(act, sketch), tint: tint))
            if let answer = act.answer {
                if act.sql != "COMMIT" { events.append(.message(events.count, from: 1, to: lane, reply(act, answer), detail: aside(act, answer), tint: answer == "23505" ? RowInk.dropped : tint)) }
            } else {
                events.append(.note(events.count, at: lane, lang.t("waits", "espera"), detail: lang.t("A's entry is in the unique index, with no `COMMIT` yet", "a entrada de A está no índice único, ainda sem `COMMIT`"), tint: RowInk.key))
            }
            if act.releases != nil {
                events.append(.message(events.count, from: 1, to: 2, "total = \(sketch.total)", detail: lang.t("conflict: B updates the row", "conflito: B atualiza a linha"), tint: RowInk.kept))
            }
            stops.append(events.count - 1)
        }
        events.append(.note(events.count, at: 1, "total = \(sketch.total)", detail: lang.t("the counter of `\(sketch.page)` after two visits", "o contador de `\(sketch.page)` depois de duas visitas"), tint: sketch.mode == .onConflict ? RowInk.kept : RowInk.dropped))
        stops.append(events.count - 1)
        return (events, notes(sketch), stops)
    }

    private func title(_ act: UpsertRaceSketch.Act) -> String {
        act.sql.contains("ON CONFLICT") ? "INSERT … ON CONFLICT" : String(act.sql.prefix { $0 != " " })
    }

    private func detail(_ act: UpsertRaceSketch.Act, _ sketch: UpsertRaceSketch) -> String? {
        switch title(act) {
        case "SELECT": "`'\(sketch.page)'`"
        case "UPDATE": "`total = \(sketch.total)`"
        case "COMMIT": nil
        default: "`('\(sketch.page)', 1)`"
        }
    }

    private func reply(_ act: UpsertRaceSketch.Act, _ answer: String) -> String {
        switch answer {
        case "": lang.t("no rows", "nenhuma linha")
        case "ok": lang.t("written", "gravou")
        default: answer
        }
    }

    private func aside(_ act: UpsertRaceSketch.Act, _ answer: String) -> String? {
        answer == "23505" ? lang.t("duplicate key", "chave duplicada") : answer == "ok" && act.sql.hasPrefix("BEGIN") ? lang.t("no `COMMIT` yet", "ainda sem `COMMIT`") : nil
    }

    private func notes(_ sketch: UpsertRaceSketch) -> [String] {
        switch sketch.mode {
        case .selectInsert: [
            lang.t("A asks whether the page has a counter. It has none.", "A pergunta se a página já tem contador. Não tem."),
            lang.t("B asks the same, before A writes. **It gets the same answer.**", "B pergunta o mesmo, antes de A gravar. **Recebe a mesma resposta.**"),
            lang.t("A inserts the row, as its `SELECT` told it to.", "A insere a linha, como o `SELECT` dela mandou."),
            lang.t("B inserts too, on an answer that is already old. The unique index refuses it.", "B também insere, com uma resposta que já envelheceu. O índice único recusa."),
            lang.t("Two visits, one counted. At least here there was an error to warn you.", "Duas visitas, uma contada. Aqui, pelo menos, houve um erro para avisar."),
        ]
        case .selectUpdate: [
            lang.t("The page already has a counter. A reads 120.", "A página já tem contador. A lê 120."),
            lang.t("B reads 120 too.", "B também lê 120."),
            lang.t("A adds 1 in the application and writes 121.", "A soma 1 na aplicação e grava 121."),
            lang.t("B did the same sum, from the same 120, and writes 121 **over it**.", "B fez a mesma conta, a partir do mesmo 120, e grava 121 **por cima**."),
            lang.t("A visit is lost, and **nobody got an error**. It is the worst case of the two.", "Uma visita se perdeu, e **ninguém recebeu erro**. É o pior dos dois casos."),
        ]
        case .onConflict: [
            lang.t("A inserts without asking. The new entry in the unique index already marks the place.", "A insere sem perguntar. A entrada nova no índice único já marca o lugar."),
            lang.t("B tries to insert, finds A's entry and **waits** to learn how A ends.", "B tenta inserir, acha a entrada de A e **espera** para saber como A termina."),
            lang.t("A commits. B wakes up, sees the conflict, locks the existing row and adds 1 to it.", "A confirma. B acorda, vê o conflito, trava a linha que existe e soma 1 nela."),
            lang.t("Two visits, two counted, no error. If A had rolled back, B would have inserted the row.", "Duas visitas, duas contadas, nenhum erro. Se A tivesse feito `ROLLBACK`, B teria inserido a linha."),
        ]
        }
    }
}

/// O arquivo da tabela depois de um DELETE e de um TRUNCATE, e o que uma transação antiga lê.
private struct EmptyingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var command = EmptyingSketch.Command.delete

    var body: some View {
        let sketch = EmptyingSketch(command), moments = sketch.moments
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $command, options: EmptyingSketch.Command.allCases.map { ($0, $0.rawValue) })
            FigureSteps(notes: moments.indices.map(note), pace: .milliseconds(2600)) { step in
                let now = moments[step]
                SideBySide(minimum: 520, spacing: 16, alignment: .center) {
                    VStack(spacing: 8) {
                        ForEach(0..<(command == .delete ? 1 : 2), id: \.self) { slot in
                            if slot < now.files.count { file(now.files[slot]) } else { file(EmptyingSketch.blank).hidden().accessibilityHidden(true) }
                        }
                    }
                    .fixedSize()
                    VStack(spacing: 10) {
                        FigureCount(value: "\(lang.decimal(Double(now.bytes), digits: 0)) B", label: lang.t("size of the table", "tamanho da tabela"), tint: RowInk.left, minimum: 214)
                        FigureCount(value: now.seen.map { "\($0)" } ?? " ", label: lang.t("rows the old transaction reads", "linhas que a transação antiga lê"), tint: now.seen == 0 ? RowInk.dropped : RowInk.kept, lit: now.seen != nil, minimum: 214)
                    }
                    .fixedSize()
                }
            }
            .id(command)
        }
    }

    private func file(_ file: EmptyingSketch.File) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous), ink = file.old ? RowInk.dropped : RowInk.left
        return VStack(alignment: .leading, spacing: 6) {
            FigureTitle(file.old ? lang.t("old file", "arquivo antigo") : file.id == 1 ? lang.t("new file", "arquivo novo") : lang.t("file of the table", "arquivo da tabela"), color: ink)
            HStack(spacing: 5) {
                ForEach(0..<EmptyingSketch.rows, id: \.self) { i in
                    let there = i < file.tuples.count, dead = there && file.tuples[i]
                    VStack(spacing: 2) {
                        ValueBox(text: "\(i + 1)", tint: dead ? RowInk.dropped : ink, look: dead ? .gone : file.old ? .faded : .idle, width: 50, height: 28)
                        FigureNote("xmax", color: RowInk.dropped).opacity(dead ? 1 : 0)
                    }
                    .opacity(there ? 1 : 0)
                }
            }
            .overlay { if file.tuples.isEmpty { FigureNote(lang.t("empty", "vazio")) } }
        }
        .padding(10)
        .background(ink.opacity(0.06), in: shape)
        .overlay(shape.strokeBorder(ink.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: file.old ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ step: Int) -> String {
        let delete = command == .delete
        switch step {
        case 0: return lang.t("An old transaction, in `REPEATABLE READ`, has already taken its snapshot, but has not touched this table yet.", "Uma transação antiga, em `REPEATABLE READ`, já tirou o snapshot dela, mas ainda não tocou nesta tabela.")
        case 1: return delete
            ? lang.t("`DELETE` goes through the rows and writes an `xmax` on each one. **They stay where they were.**", "O `DELETE` passa pelas linhas e grava um `xmax` em cada uma. **Elas ficam onde estavam.**")
            : lang.t("`TRUNCATE` doesn't read any row: it creates **an empty file** and makes the table point to it.", "O `TRUNCATE` não lê linha nenhuma: cria **um arquivo vazio** e faz a tabela apontar para ele.")
        case 2: return delete
            ? lang.t("After `COMMIT`, new transactions see an empty table. The file has not shrunk.", "Depois do `COMMIT`, as transações novas veem a tabela vazia. O arquivo não encolheu.")
            : lang.t("At `COMMIT` the old file is deleted. Until then, a `ROLLBACK` would go back to it.", "No `COMMIT`, o arquivo antigo é apagado. Até ali, um `ROLLBACK` voltaria a ele.")
        case 3: return delete
            ? lang.t("The old transaction reads the table: for its snapshot, the `xmax` is from the future. **It sees the 4 rows.**", "A transação antiga lê a tabela: para o snapshot dela, o `xmax` é do futuro. **Ela vê as 4 linhas.**")
            : lang.t("The old transaction reads the table and finds the new file. **It sees 0 rows**, though its snapshot is from before.", "A transação antiga lê a tabela e acha o arquivo novo. **Ela vê 0 linhas**, embora o snapshot dela seja de antes.")
        default: return delete
            ? lang.t("With that transaction finished, `VACUUM` removes the four rows and gives back the page, which was left empty at the end of the file.", "Com aquela transação encerrada, o `VACUUM` remove as quatro linhas e devolve a página, que ficou vazia no fim do arquivo.")
            : lang.t("There is nothing left for `VACUUM` to clean.", "Não sobrou nada para o `VACUUM` limpar.")
        }
    }
}
