import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A two-row `INSERT` from left to right, with each trigger at the moment it's called.
struct TriggerFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var renamed = false
    @State private var fix = TriggerRun.Fix.correct
    @State private var after = TriggerRun.After.rows
    @State private var width: CGFloat = 720

    private var fixer: String { renamed ? "zz_corrige" : "corrige" }

    var body: some View {
        let run = TriggerRun(fixer: fixer, fix: fix, after: after)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Name of the trigger that fixes", "Nome do trigger que corrige"), selection: $renamed, options: [(false, "corrige"), (true, "zz_corrige")])
                FigurePicker(label: lang.t("What it returns for the negative balance", "O que ele devolve para o saldo negativo"), selection: $fix, options: [
                    (.correct, lang.t("returns NEW, fixed", "devolve NEW, corrigido")), (.discard, lang.t("returns NULL", "devolve NULL")),
                ])
                FigurePicker(label: "AFTER", selection: $after, options: [
                    (.rows, lang.t("AFTER per row", "AFTER por linha")), (.statement, lang.t("per statement", "por instrução")), (.deferred, lang.t("deferred", "adiado")),
                ])
            }
            Text(verbatim: "INSERT INTO accounts (id, holder, balance)\nVALUES (10, 'Fábio', 50), (11, 'Gisele', -5);")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            FigureSteps(notes: run.frames.indices.map { note(run, $0) }, pace: .milliseconds(2300)) { step in
                let frame = run.frames[step]
                VStack(spacing: 14) {
                    timeline(run, frame, step)
                    HStack(alignment: .top, spacing: 12) {
                        table(frame)
                        queue(frame)
                    }
                    .frame(maxWidth: 560 * scale.figureScale)
                    ValueChip(name: lang.t("AFTER calls if there were 1,000 rows", "chamadas AFTER se fossem 1.000 linhas"),
                              value: Numbers.integer(TriggerRun.afterCalls(after, rows: 1000), language: lang), tint: TokenPalette.type)
                }
            }
            .id([AnyHashable(renamed), fix, after])
        }
    }

    // MARK: The timeline

    /// The text only grows until "statement" and "depois_" fit whole in one of the five columns.
    private var labelFactor: CGFloat { min(max((width - 24) / 5 / 58, 1), 1.4) }

    private func timeline(_ run: TriggerRun, _ frame: TriggerRun.Frame, _ step: Int) -> some View {
        let now: TriggerRun.Stage? = frame.slot?.stage ?? (frame.committing ? .commit : nil)
        return HStack(alignment: .top, spacing: 6) {
            ForEach(TriggerRun.Stage.allCases, id: \.self) { stage in
                let slots = run.slots.filter { $0.stage == stage }
                VStack(spacing: 5) {
                    // The names sit on the ruler, with one line or two.
                    ZStack(alignment: .bottom) {
                        ForEach(TriggerRun.Stage.allCases, id: \.self) { Text(name($0)).hidden() }
                        Text(name(stage)).foregroundStyle(now == stage ? TokenPalette.keyword : Theme.secondary)
                    }
                    .font(Theme.scaled(11, scale: scale, maxFactor: labelFactor, weight: .semibold))
                    .multilineTextAlignment(.center)
                    Capsule().fill(reached(stage, now) ? TokenPalette.keyword : Theme.hairline).frame(height: 3)
                    ForEach(slots) { slot in card(slot, frame) }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: 720, minHeight: 158 * scale.figureScale, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func reached(_ stage: TriggerRun.Stage, _ now: TriggerRun.Stage?) -> Bool { now.map { stage.rawValue <= $0.rawValue } ?? false }

    private func name(_ stage: TriggerRun.Stage) -> String {
        switch stage {
        case .start: lang.t("statement starts", "a instrução começa")
        case .first: lang.t("row 10", "linha 10")
        case .second: lang.t("row 11", "linha 11")
        case .end: lang.t("statement ends", "a instrução acaba")
        case .commit: "COMMIT"
        }
    }

    private func card(_ slot: TriggerRun.Slot, _ frame: TriggerRun.Frame) -> some View {
        let effect = frame.effects[slot.id], active = frame.slot == slot, tint = tint(slot, effect), shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return VStack(spacing: 1) {
            // With no room for the full name, it wraps at the underscore: cut off, the three
            // `after_` looked the same.
            Text(verbatim: slot.trigger?.replacing("_", with: "_\u{200B}") ?? lang.t("write", "grava"))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .font(Theme.scaled(11, scale: scale, maxFactor: labelFactor, weight: .semibold, design: slot.trigger == nil ? .default : .monospaced))
                .foregroundStyle(effect == nil ? Theme.tertiary : Theme.text)
            Text(verbatim: effect.map { words($0, slot) } ?? " ")
                .lineLimit(1)
                .font(Theme.scaled(10.5, scale: scale, maxFactor: labelFactor, design: .monospaced))
                .foregroundStyle(effect.map { bad($0) ? Theme.fail : Theme.secondary } ?? Theme.tertiary)
        }
        .minimumScaleFactor(0.92)
        .padding(.horizontal, 1).padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(effect == nil ? 0 : active ? 0.34 : 0.13), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(active ? 1 : effect == nil ? 0.35 : 0.5), style: StrokeStyle(lineWidth: active ? 1.75 : 1, dash: effect == nil ? [3, 2.5] : [])))
        .accessibilityElement(children: .combine)
        .accessibilityValue(effect == nil ? lang.t("not called", "não chamado") : "")
    }

    private func bad(_ effect: TriggerRun.Effect) -> Bool {
        switch effect {
        case .refused, .discarded: true
        default: false
        }
    }

    private func tint(_ slot: TriggerRun.Slot, _ effect: TriggerRun.Effect?) -> Color {
        if let effect, bad(effect) { return Theme.fail }
        if slot.trigger == nil { return TokenPalette.identifier }
        return slot.stage.rawValue <= TriggerRun.Stage.second.rawValue ? Theme.warn : TokenPalette.type
    }

    private func words(_ effect: TriggerRun.Effect, _ slot: TriggerRun.Slot) -> String {
        switch effect {
        case .ran: slot.row.map { "id \($0)" } ?? lang.t("once", "uma vez")
        case .kept(let value): "\(value)"
        case .changed(let old, let new): "\(minus(old)) → \(new)"
        case .discarded: "NULL"
        case .refused: lang.t("error", "erro")
        case .written: "id \(slot.row ?? 0)"
        case .sees(let n): lang.t(n == 1 ? "1 row" : "\(n) rows", n == 1 ? "1 linha" : "\(n) linhas")
        }
    }

    private func minus(_ value: Int) -> String { value < 0 ? "−\(-value)" : "\(value)" }

    // MARK: The table and the queue

    private func table(_ frame: TriggerRun.Frame) -> some View {
        panel("accounts", frame.table.isEmpty ? lang.t("no new row", "nenhuma linha nova")
            : frame.committed ? lang.t("everyone sees it", "todos veem") : lang.t("only this transaction sees it", "só esta transação vê"), tint: TokenPalette.identifier) {
            ForEach(TriggerRun.rows, id: \.id) { planned in
                let row = frame.table.first { $0.id == planned.id }
                SceneCell(text: row.map { "\($0.id)  \($0.name)  \($0.balance)" } ?? " ", tint: TokenPalette.identifier, look: row == nil ? .ghost : .plain)
                    .frame(height: 24 * scale.figureScale)
            }
        }
    }

    private func queue(_ frame: TriggerRun.Frame) -> some View {
        panel(lang.t("AFTER queue", "fila dos AFTER"), after == .statement ? lang.t("nothing per row to keep", "nada por linha a guardar") : lang.t("calls waiting", "chamadas à espera"), tint: TokenPalette.type) {
            ForEach(0..<2, id: \.self) { i in
                let waiting = frame.queue.indices.contains(i) ? frame.queue[i] : nil
                SceneCell(text: waiting.map { "\($0.trigger ?? "")  \($0.row ?? 0)" } ?? " ", tint: TokenPalette.type, look: waiting == nil ? .ghost : .plain)
                    .frame(height: 24 * scale.figureScale)
            }
        }
    }

    private func panel(_ title: String, _ detail: String, tint: Color, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { heading(title, detail, tint) }
                VStack(alignment: .leading, spacing: 0) { heading(title, detail, tint) }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func heading(_ title: String, _ detail: String, _ tint: Color) -> some View {
        Text(verbatim: title).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(tint).lineLimit(1)
        Text(verbatim: detail).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.85)
    }

    // MARK: As notas

    private func note(_ run: TriggerRun, _ step: Int) -> String {
        let frame = run.frames[step]
        guard let slot = frame.slot, let effect = frame.effects[slot.id] else {
            if !frame.committing {
                return lang.t("Two rows, the second with a negative balance. `\(fixer)` and `recusa` are both `BEFORE … FOR EACH ROW`, and between them only the **alphabetical order of the names** decides.",
                              "Duas linhas, a segunda com saldo negativo. `\(fixer)` e `recusa` são os dois `BEFORE … FOR EACH ROW`, e entre eles só a **ordem alfabética dos nomes** decide.")
            }
            let count = frame.table.count
            if !frame.committed {
                return lang.t("The `COMMIT` arrived, and it still has work to do: the queued calls run now, before the transaction ends. An error in one of them undoes everything.",
                              "O `COMMIT` chegou e ainda tem trabalho: as chamadas da fila rodam agora, antes de a transação terminar. Um erro numa delas desfaz tudo.")
            }
            let seen = lang.t("Only now \(count == 1 ? "does the row become" : "do the rows become") visible to the other sessions. The answer to the `INSERT` had been `INSERT 0 \(count)`.",
                              "Só agora as outras sessões enxergam \(count == 1 ? "a linha" : "as linhas"). A resposta do `INSERT` tinha sido `INSERT 0 \(count)`.")
            return (after == .deferred ? lang.t("The queue is empty, and the `COMMIT` ends. ", "A fila esvaziou, e o `COMMIT` termina. ")
                : lang.t("`COMMIT`. All the triggers had already run. ", "`COMMIT`. Todos os triggers já tinham rodado. ")) + seen
        }
        let row = slot.row ?? 0
        switch effect {
        case .ran where slot.stage == .start:
            return lang.t("`BEFORE STATEMENT`: once, before any row. It would run even if the `INSERT` brought none.", "`BEFORE STATEMENT`: uma vez, antes de qualquer linha. Rodaria mesmo que o `INSERT` não trouxesse nenhuma.")
        case .ran where slot.stage == .commit:
            return lang.t("`after_lin` for row \(row), put off until the `COMMIT`. This is how a rule is checked that only has to hold at the end of the transaction.",
                          "`after_lin` da linha \(row), adiado até o `COMMIT`. É assim que se confere uma regra que só precisa valer no fim da transação.")
        case .ran where slot.row != nil:
            return row == 10
                ? lang.t("Only now, with **all the rows written**, does the queue start: `after_lin` for row 10. If it reads the table, it already finds \(frame.table.count == 1 ? "the row" : "both rows").",
                         "Só agora, com **todas as linhas gravadas**, a fila anda: `after_lin` da linha 10. Se ele ler a tabela, já acha \(frame.table.count == 1 ? "a linha" : "as duas").")
                : lang.t("`after_lin` for row 11. One call per row, in the order they were queued.", "`after_lin` da linha 11. Uma chamada por linha, na ordem em que entraram na fila.")
        case .ran:
            return after == .deferred
                ? lang.t("`AFTER STATEMENT` runs at the end of the statement. The calls to `after_lin` stay in the queue: they were created as `INITIALLY DEFERRED`.",
                         "O `AFTER STATEMENT` roda no fim da instrução. As chamadas de `after_lin` ficam na fila: ele foi criado `INITIALLY DEFERRED`.")
                : lang.t("`AFTER STATEMENT` closes the statement: once, after the calls per row.", "O `AFTER STATEMENT` fecha a instrução: uma vez, depois das chamadas por linha.")
        case .sees:
            return lang.t("A single call, with all the new rows in a table: `REFERENCING NEW TABLE AS new_rows`. With a thousand rows it would still be one.",
                          "Uma chamada só, com todas as linhas novas numa tabela: `REFERENCING NEW TABLE AS new_rows`. Com mil linhas, continuaria sendo uma.")
        case .kept(let value):
            return slot.trigger == fixer
                ? lang.t("`\(fixer)` receives row \(row) before it is written. The balance is fine, and it returns `NEW` as it came.", "O `\(fixer)` recebe a linha \(row) antes de ela ser gravada. O saldo está certo, e ele devolve `NEW` como veio.")
                : row == 11
                    ? lang.t("`recusa` receives the `NEW` the previous trigger returned. It sees \(value), not −5, and lets it through.", "O `recusa` recebe o `NEW` que o trigger anterior devolveu. Ele vê \(value), não −5, e deixa passar.")
                    : lang.t("`recusa` looks at row \(row) and has nothing against it.", "O `recusa` olha a linha \(row) e não tem nada contra.")
        case .changed(let old, let new):
            return lang.t("`\(fixer)` changes the row on its way: \(minus(old)) becomes \(new). Whoever wrote the `INSERT` isn't told.", "O `\(fixer)` muda a linha no caminho: \(minus(old)) vira \(new). Quem escreveu o `INSERT` não fica sabendo.")
        case .discarded:
            return lang.t("`RETURN NULL`: **the row disappears**, without an error. The triggers left for it aren't called, and it isn't written or queued.",
                          "`RETURN NULL`: **a linha some**, sem erro. Os triggers que faltavam para ela não são chamados, e ela não é gravada nem entra na fila.")
        case .refused(let value):
            return lang.t("By name, `recusa` comes before `zz_corrige`. It sees \(minus(value)) and raises an error. **The whole statement is undone**, including row 10, which was already written.",
                          "Pelo nome, `recusa` vem antes de `zz_corrige`. Ele vê \(minus(value)) e levanta um erro. **A instrução inteira é desfeita**, inclusive a linha 10, que já estava gravada.")
        case .written:
            return after == .statement
                ? lang.t("Row \(row) is written, and it is also kept for the table of new rows.", "A linha \(row) é gravada, e também fica guardada para a tabela de linhas novas.")
                : lang.t("Row \(row) is written, and `after_lin` **goes into the queue**. It doesn't run yet.", "A linha \(row) é gravada, e o `after_lin` **entra na fila**. Ele ainda não roda.")
        }
    }
}
