import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 17: when each partition leaves the plan, and what it costs to throw away a month.
enum C17PartitionFigures: String, FigureGroup {
    case partitionPruning = "partition-pruning"
    case retention = "retention-drop-vs-delete"

    var body: some View {
        switch self {
        case .partitionPruning: PruningFigure()
        case .retention: RetentionFigure()
        }
    }
}

private extension AppLanguage {
    func month(_ i: Int) -> String {
        t(["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][i],
          ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"][i])
    }
}

// MARK: Pruning

private struct PruningFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = 0

    var body: some View {
        let shown = EventPartitions.prunings[chosen]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The value comes from", "O valor vem de"), selection: $chosen, options: EventPartitions.prunings.indices.map { ($0, name(EventPartitions.prunings[$0].id)) })
            LiveSQL(command(shown), reserving: EventPartitions.prunings.map(command))
            FigureSteps(notes: notes(shown)) { PruningStage(shown: shown, step: $0) }.id(shown.id)
        }
    }

    private func command(_ item: EventPartitions.Pruning) -> String {
        item.id == "join" ? "JOIN events e ON \(item.condition)\n  -- " + lang.t("v has two dates", "v tem duas datas") : "WHERE \(item.condition)"
    }

    private func name(_ id: String) -> String {
        switch id {
        case "constant": lang.t("the command", "o comando")
        case "parameter": "$1"
        case "subquery": lang.t("a subquery", "uma subconsulta")
        case "join": lang.t("a join", "um join")
        default: "date_trunc"
        }
    }

    private func notes(_ item: EventPartitions.Pruning) -> [String] {
        let pages = lang.number(item.pages)
        return switch item.id {
        case "constant": [
            lang.t("Both dates are written in the command. The planner compares them with the bounds of each partition and discards **11** on the spot.",
                   "As duas datas estão escritas no comando. O planner as compara com os limites de cada partição e descarta **11** ali mesmo."),
            lang.t("The executor opens what the plan has, a single partition. `EXPLAIN` does not even show an `Append`.",
                   "O executor abre o que o plano tem, uma partição só. O `EXPLAIN` nem mostra um `Append`."),
            lang.t("Only March is read: **\(pages) pages**.", "Só março é lida: **\(pages) páginas**."),
        ]
        case "parameter": [
            lang.t("A generic plan has to work for any value, and `$1` has none yet. All 12 partitions go into the plan.",
                   "Um plano genérico tem de servir para qualquer valor, e `$1` ainda não tem nenhum. As 12 partições entram no plano."),
            lang.t("Execution starts with `$1` filled in. The executor does the comparison the planner could not do and drops 11 branches: `Subplans Removed: 11`. The same happens with `now()`.",
                   "A execução começa com `$1` preenchido. O executor faz a comparação que o planner não pôde fazer e tira 11 ramos: `Subplans Removed: 11`. Com `now()` acontece o mesmo."),
            lang.t("Only March is read, the same **\(pages) pages** as with the dates in the command.",
                   "Só março é lida, as mesmas **\(pages) páginas** de quando as datas estavam no comando."),
        ]
        case "subquery": [
            lang.t("The value is the result of another query, which has not run. All 12 partitions go into the plan.",
                   "O valor é o resultado de outra consulta, que ainda não rodou. As 12 partições entram no plano."),
            lang.t("At startup it still has not run. All 12 partitions are opened.",
                   "Ao iniciar, ela continua sem ter rodado. As 12 partições são abertas."),
            lang.t("The subquery returns November 15, and only now does the executor know what to skip. Ten branches show `never executed`; the other two are read: **\(pages) pages**.",
                   "A subconsulta devolve 15 de novembro, e só agora o executor sabe o que pular. Dez ramos aparecem como `never executed`; os outros dois são lidos: **\(pages) páginas**."),
        ]
        case "join": [
            lang.t("The value comes from each row of `v`. All 12 partitions go into the plan, on the inner side of the `Nested Loop`.",
                   "O valor vem de cada linha de `v`. As 12 partições entram no plano, do lado de dentro do `Nested Loop`."),
            lang.t("At startup no row of `v` has been read. All 12 partitions are opened.",
                   "Ao iniciar, nenhuma linha de `v` foi lida. As 12 partições são abertas."),
            lang.t("First loop: `v.t` is March 1. Only March's index is searched.",
                   "Primeira volta: `v.t` é 1º de março. Só o índice de março é consultado."),
            lang.t("Second loop: July 1. The choice is made again, and now it is July. The other ten end as `never executed`, and both loops together read **\(pages) pages**.",
                   "Segunda volta: 1º de julho. A escolha é refeita, e agora é julho. As outras dez terminam como `never executed`, e as duas voltas juntas leram **\(pages) páginas**."),
        ]
        default: [
            lang.t("The planner cannot tell for which dates `date_trunc` would give March 1. All 12 partitions go into the plan.",
                   "O planner não sabe para quais datas o `date_trunc` daria 1º de março. As 12 partições entram no plano."),
            lang.t("At startup the answer still depends on each row. Nothing drops out.",
                   "Ao iniciar, a resposta continua dependendo de cada linha. Nada sai."),
            lang.t("Every row of the 12 partitions is read to compute it: **\(pages) pages** to return the 8,166 rows of March.",
                   "Todas as linhas das 12 partições são lidas para fazer a conta: **\(pages) páginas** para devolver as 8.166 linhas de março."),
        ]
        }
    }
}

private struct PruningStage: View {
    private enum State { case waiting, gone(EventPartitions.Moment), read }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shown: EventPartitions.Pruning
    let step: Int

    private var moment: EventPartitions.Moment { EventPartitions.Moment(rawValue: min(step, 2))! }
    /// The partitions read up to this step, over the loops already done.
    private var read: Set<Int> { step < 2 ? [] : Set(shown.read.prefix(step - 1).joined()) }
    private var last: Bool { step == 1 + shown.read.count }

    private func state(_ i: Int) -> State {
        if read.contains(i) { return .read }
        guard let known = shown.known, known.rawValue <= moment.rawValue else { return .waiting }
        // In the join, each loop chooses again: July only stops waiting when its turn comes.
        return shown.read.count > 1 && !last ? .waiting : shown.kept.contains(i) ? .waiting : .gone(known)
    }

    private func left(after moment: EventPartitions.Moment) -> Int { shown.known.map { $0.rawValue <= moment.rawValue } == true ? shown.kept.count : 12 }

    var body: some View {
        VStack(spacing: 14) {
            timeline
            ViewThatFits(in: .horizontal) {
                partitions(12)
                partitions(6)
                partitions(4)
            }
            ScoreRow {
                score(left(after: .planning), lang.t("in the plan", "no plano"), at: 0)
                score(left(after: .startup), lang.t("opened", "abertas"), at: 1)
                score(read.count, lang.t("read", "lidas"), at: 2)
                ScoreTile(last ? lang.number(shown.pages) : "—", lang.t("pages", "páginas"), tint: shown.known == nil ? AccessInk.wasted : AccessInk.kept, lit: last, minimum: 66)
            }
        }
    }

    private func score(_ value: Int, _ label: String, at: Int) -> some View {
        ScoreTile(step >= at ? "\(value)" : "—", label, tint: value == 12 ? AccessInk.wasted : AccessInk.kept, lit: step >= at, minimum: 66)
    }

    /// The three moments, and at which of them the value appears.
    private var timeline: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(EventPartitions.Moment.allCases, id: \.self) { each in
                let now = each == moment, passed = each.rawValue < moment.rawValue
                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Rectangle().fill(each == .planning ? .clear : passed || now ? AccessInk.now : Theme.hairline).frame(height: 2)
                        Circle().fill(now || passed ? AccessInk.now : Theme.hairline).frame(width: 11, height: 11)
                        Rectangle().fill(each == .execution ? .clear : passed ? AccessInk.now : Theme.hairline).frame(height: 2)
                    }
                    Text(label(each)).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: now ? .bold : .medium)).foregroundStyle(now ? AccessInk.now : Theme.secondary).fixedSize()
                    if shown.known == each {
                        let known = each.rawValue <= moment.rawValue
                        KeyChip(known ? value : lang.t("value?", "valor?"), tint: known ? AccessInk.kept : Theme.tertiary, look: known ? .lit : .ghost, size: 11)
                    } else {
                        KeyChip(" ", size: 11).hidden()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: 560 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private var value: String { shown.id == "join" ? "v.t = \(step < 3 ? "2025-03-01" : "2025-07-01")" : shown.value }

    private func label(_ moment: EventPartitions.Moment) -> String {
        switch moment {
        case .planning: lang.t("plan", "planejar")
        case .startup: lang.t("start", "iniciar")
        case .execution: lang.t("run", "executar")
        }
    }

    private func partitions(_ columns: Int) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(0..<12 / columns, id: \.self) { row in
                GridRow { ForEach(0..<columns, id: \.self) { partition(row * columns + $0) } }
            }
        }
    }

    private func partition(_ i: Int) -> some View {
        let state = state(i), shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let (tint, note): (Color, String) = switch state {
        case .waiting: (AccessInk.table, " ")
        case .read: (shown.known == nil && i != 2 ? AccessInk.wasted : AccessInk.kept, lang.t("read", "lida"))
        case .gone: (Theme.tertiary, lang.t("out", "fora"))
        }
        let out = if case .gone = state { true } else { false }
        return VStack(spacing: 1) {
            Text(lang.month(i)).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(out ? Theme.tertiary : Theme.text)
            Text(lang.number(EventPartitions.rows[i])).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                .foregroundStyle(out ? Theme.tertiary : Theme.secondary)
            Text(note).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint)
        }
        .fixedSize()
        .frame(width: 50 * scale.figureScale)
        .padding(.vertical, 6)
        .background(tint.opacity(out ? 0 : 0.16), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(out ? 0.4 : 0.7), style: StrokeStyle(lineWidth: 1, dash: out ? [3, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Retention

private struct RetentionFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var rows = 8_165

    private static let sizes = [8_165, 1_000_000, 100_000_000, 1_000_000_000]

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rows in the month", "Linhas no mês"), selection: $rows, options: Self.sizes.map { ($0, name($0)) })
            FigureSteps(notes: notes) { RetentionStage(rows: rows, step: $0) }
        }
    }

    private func name(_ rows: Int) -> String {
        switch rows {
        case 1_000_000: lang.t("1 million", "1 milhão")
        case 100_000_000: lang.t("100 million", "100 milhões")
        case 1_000_000_000: lang.t("1 billion", "1 bilhão")
        default: lang.number(rows)
        }
    }

    private var notes: [String] {
        [lang.t("The same events, in a plain table and in a partitioned one. January has to go.",
                "Os mesmos eventos, numa tabela comum e numa particionada. Janeiro tem de sair."),
         lang.t("`DELETE` marks each row as dead, one by one, and each mark is a record in the WAL. With `DROP`, the partition comes off and its file is deleted: only the catalog changes.",
                "O `DELETE` marca cada linha como morta, uma a uma, e cada marca é um registro no WAL. Com o `DROP`, a partição se solta e o arquivo dela é apagado: só o catálogo muda."),
         lang.t("`VACUUM` frees January's pages for new rows of the same table. The file stays the size it was, and the system does not get the space back.",
                "O `VACUUM` libera as páginas de janeiro para linhas novas da mesma tabela. O arquivo continua do mesmo tamanho, e o sistema não recebe o espaço de volta.")]
    }
}

private struct RetentionStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let rows: Int
    let step: Int

    var body: some View {
        VStack(spacing: 14) {
            SideBySide(minimum: 600, spacing: 14) {
                FigureTile {
                    side("DELETE", lang.t("plain table, one file", "tabela comum, um arquivo só")) {
                        Ribbon(count: MonthRetention.pages, tint: AccessInk.table, marks: [.init(range: 0..<MonthRetention.januaryPages, tint: [AccessInk.now, AccessInk.wasted, AccessInk.kept.opacity(0.55)][step])], height: 30)
                    } state: {
                        [lang.t("January is at the start of the file", "janeiro está no começo do arquivo"),
                         lang.t("dead rows, still in the file", "linhas mortas, ainda no arquivo"),
                         lang.t("free pages, in a file of the same size", "páginas livres, num arquivo do mesmo tamanho")][step]
                    }
                }
                FigureTile {
                    side("DETACH + DROP", lang.t("partitioned table, 12 files", "tabela particionada, 12 arquivos")) {
                        HStack(spacing: 3) {
                            ForEach(0..<12, id: \.self) { i in
                                let gone = i == 0 && step > 0
                                RoundedRectangle(cornerRadius: 3).fill((i == 0 ? AccessInk.now : AccessInk.table).opacity(gone ? 0 : i == 0 ? 1 : 0.2))
                                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(gone ? Theme.tertiary : AccessInk.table.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: gone ? [3, 3] : [])))
                            }
                        }
                        .frame(height: 30 * scale.figureScale)
                    } state: {
                        step == 0 ? lang.t("January is the first file", "janeiro é o primeiro arquivo") : lang.t("the file is gone, and the disk has the space", "o arquivo sumiu, e o disco tem o espaço de volta")
                    }
                }
            }
            wal
        }
        .frame(maxWidth: 760 * scale.figureScale)
    }

    private func side(_ command: String, _ title: String, @ViewBuilder drawing: () -> some View, state: () -> String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            KeyChip(command, tint: TokenPalette.keyword, look: .lit)
            Text(title).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            drawing()
            Text(state()).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The WAL of both, on the same logarithmic ruler: from 1 kB to 100 GB.
    private var wal: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(lang.t("WAL written (each mark on the scale is 10 times the previous one)", "WAL escrito (cada marca da régua vale 10 vezes a anterior)"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            bar("DELETE", bytes: step == 0 ? 0 : MonthRetention.deleteWAL(rows: rows), tint: AccessInk.wasted, prefix: "")
            bar("DROP", bytes: step == 0 ? 0 : MonthRetention.dropWAL, tint: AccessInk.kept, prefix: lang.t("up to ", "até "))
        }
    }

    private func bar(_ name: String, bytes: Int, tint: Color, prefix: String) -> some View {
        let length = bytes == 0 ? 0 : (log10(Double(bytes)) - 3) / 8
        return HStack(spacing: 8) {
            Text(name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).frame(width: 56 * scale.figureScale, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    ForEach(0..<9) { i in Rectangle().fill(Theme.hairline).frame(width: 1).offset(x: proxy.size.width * CGFloat(i) / 8) }
                    RoundedRectangle(cornerRadius: 3).fill(tint.opacity(0.75)).frame(width: proxy.size.width * length)
                }
            }
            .frame(height: 16 * scale.figureScale)
            Text(bytes == 0 ? "—" : prefix + size(bytes)).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit()).foregroundStyle(tint).contentTransition(.numericText()).frame(width: 84 * scale.figureScale, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// Like `pg_size_pretty`, in steps of 1,024.
    private func size(_ bytes: Int) -> String {
        let value = Double(bytes)
        return switch value {
        case ..<1_048_576: "\(lang.fraction(value / 1024, digits: 0)) kB"
        case ..<1_073_741_824: "\(lang.fraction(value / 1_048_576, digits: 0)) MB"
        default: "\(lang.fraction(value / 1_073_741_824, digits: 1)) GB"
        }
    }
}
