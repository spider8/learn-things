import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The index built while the table is in use: the rows already in it, the two catalog marks and who
/// makes it wait.
struct IndexBuildFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var cancel = IndexBuildStory.Cancel.never

    var body: some View {
        let story = IndexBuildStory(cancel: cancel)
        VStack(spacing: 14) {
            NamedPicker(label: lang.t("Cancel it", "Cancelar"), selection: $cancel, options: [
                (.never, lang.t("no", "não")), (.first, lang.t("in the first wait", "na primeira espera")), (.last, lang.t("in the last wait", "na última espera")),
            ])
            FigureSteps(notes: notes, pace: .milliseconds(3000)) { step in
                VStack(spacing: 14) {
                    IndexBuildScene(before: step > 0 ? story.moments[step - 1] : nil, now: story.moments[step])
                    LockTimeline(script: story.script, step: step, roles: roles, remarks: remarks(story))
                }
            }
            .id(cancel)
        }
    }

    private var roles: [String: String] {
        ["A": "app", "B": lang.t("index", "índice"), "C": "app", "D": lang.t("report", "relatório")]
    }

    /// The steps without SQL are the `CREATE INDEX`'s own, which carries on by itself.
    private func remarks(_ story: IndexBuildStory) -> [Int: String] {
        var out = [Int: String]()
        for (step, item) in story.script.steps.enumerated() where item.session == "B" && item.sql.isEmpty {
            if case .run = item.action { out[step] = lang.t("first read done: turns on `indisready`", "primeira leitura pronta: liga `indisready`") }
            if case .request = item.action { out[step] = lang.t("second read done; waits for D", "segunda leitura pronta; espera por D") }
            if case .fail = item.action { out[step] = lang.t("cancelled: `57014`", "cancelado: `57014`") }
        }
        return out
    }

    private var notes: [String] {
        let start = [
            lang.t("A report opened a `REPEATABLE READ` transaction and read **another** table. It will matter only at the end.",
                   "Um relatório abriu uma transação `REPEATABLE READ` e leu **outra** tabela. Ele só vai importar no fim."),
            lang.t("The app inserted row 6 and has not committed. This transaction does not know that an index is coming.",
                   "A aplicação inseriu a linha 6 e ainda não deu `COMMIT`. Essa transação não sabe que um índice vem aí."),
            lang.t("The index enters the catalog empty, with both flags off. Before reading the table, B waits for whoever was already writing in it.",
                   "O índice entra no catálogo vazio, com as duas marcas desligadas. Antes de ler a tabela, B espera quem já escrevia nela."),
            lang.t("Row 7 arrives and nobody stops it. It does not go into the index either: with `indisready` off, writes ignore it.",
                   "A linha 7 chega e ninguém a barra. No índice ela também não entra: com `indisready` desligada, as escritas o ignoram."),
        ]
        if cancel == .first {
            return start + [
                lang.t("Cancelled here, the command leaves an empty index with both flags off. It is garbage, and cheap garbage.",
                       "Cancelado aqui, o comando deixa um índice vazio com as duas marcas desligadas. É lixo, e lixo barato."),
                lang.t("New rows do not touch it. The name is taken, though: the next `CREATE INDEX` with it fails until a `DROP`.",
                       "As linhas novas não o tocam. Mas o nome está ocupado: o próximo `CREATE INDEX` com ele falha até um `DROP`."),
            ]
        }
        return start + [
            lang.t("A ends. B takes a snapshot, reads the table and puts rows 1 to 7 in the index.", "A termina. B tira um snapshot, lê a tabela e põe as linhas 1 a 7 no índice."),
            lang.t("Row 8 arrives **while** B builds. It is not in B's snapshot, and the flag is still off: it is missing from the index.",
                   "A linha 8 chega **enquanto** B constrói. Não está no snapshot de B, e a marca continua desligada: ela falta no índice."),
            lang.t("The first read is over, and B turns on `indisready`. From here on every write takes care of the index.",
                   "A primeira leitura acabou, e B liga `indisready`. Daqui em diante toda escrita cuida do índice."),
            lang.t("Row 9 goes into the index by the hand of whoever inserted it. Only row 8 is still missing.", "A linha 9 entra no índice pela mão de quem a inseriu. Só a linha 8 continua faltando."),
            lang.t("The second read finds row 8. The index is complete, and B waits again: D has a snapshot older than this read, and could look in the index for a row that is not there.",
                   "A segunda leitura acha a linha 8. O índice está completo, e B espera de novo: D tem um snapshot anterior a essa leitura, e poderia procurar no índice uma linha que não está nele."),
        ] + (cancel == .last ? [
            lang.t("Cancelled here, `indisready` stays on and `indisvalid` stays off.", "Cancelado aqui, `indisready` fica ligada e `indisvalid`, desligada."),
            lang.t("This is the expensive garbage: every write still pays for the index, and no query uses it.", "Este é o lixo caro: toda escrita continua pagando pelo índice, e nenhuma consulta o usa."),
        ] : [
            lang.t("D ends, and B turns on `indisvalid`. Now the planner can use the index. Nobody of the app waited.",
                   "D termina, e B liga `indisvalid`. Agora o planner pode usar o índice. Ninguém da aplicação esperou."),
        ])
    }
}

private struct IndexBuildScene: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let before: IndexBuildStory.Moment?
    let now: IndexBuildStory.Moment

    var body: some View {
        VStack(spacing: 8) {
            strip(lang.t("table", "tabela"), now.table, was: before?.table ?? now.table, tint: TokenPalette.type)
            strip(lang.t("index", "índice"), now.index, was: before?.index ?? [], tint: TokenPalette.identifier).opacity(now.exists ? 1 : 0.4)
            HStack(spacing: 10) {
                flag("indisready", now.ready, lang.t("writes maintain it", "as escritas o mantêm"))
                flag("indisvalid", now.valid, lang.t("queries use it", "as consultas o usam"))
            }
            .padding(.top, 4)
            .opacity(now.exists ? 1 : 0.4)
        }
        .frame(maxWidth: 520 * scale.figureScale)
    }

    private func strip(_ name: String, _ rows: [Int], was: [Int], tint: Color) -> some View {
        HStack(spacing: 4) {
            FigureTitle(name, color: tint).fixedSize().frame(width: 58 * scale.figureScale, alignment: .leading)
            ForEach(1...10, id: \.self) { row in
                let missing = now.exists && !rows.contains(row) && now.table.contains(row)
                SceneCell(text: rows.contains(row) || missing ? "\(row)" : "", tint: tint, look: !rows.contains(row) ? .ghost : was.contains(row) ? .plain : .lit)
                    .opacity(rows.contains(row) || missing ? 1 : 0.35)
            }
        }
        .frame(height: 26 * scale.figureScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(rows.isEmpty ? lang.t("empty", "vazio") : rows.map(String.init).joined(separator: ", "))
    }

    private func flag(_ name: String, _ on: Bool, _ meaning: String) -> some View {
        let tint = on ? Theme.pass : Theme.tertiary
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: on ? "lightbulb.fill" : "lightbulb").foregroundStyle(tint).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                FigureTitle("\(name) = \(on ? "t" : "f")", color: on ? Theme.pass : Theme.secondary, mono: true)
                FigureNote(meaning).strikethrough(!on, color: Theme.tertiary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(on ? 0.12 : 0.04), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(meaning)")
        .accessibilityValue(on ? lang.t("yes", "sim") : lang.t("no", "não"))
    }
}
