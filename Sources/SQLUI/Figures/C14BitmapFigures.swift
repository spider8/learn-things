import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 14: in what order the table pages are visited, and the ranges a BRIN discards.
enum C14BitmapFigures: String, FigureGroup {
    case bitmapScan = "bitmap-scan"
    case brinRanges = "brin-ranges"

    var body: some View {
        switch self {
        case .bitmapScan: BitmapFigure()
        case .brinRanges: BrinFigure()
        }
    }
}

// MARK: The visits to the table

private enum HeapPath: String, CaseIterable {
    case index, bitmap, small, and, seq

    var condition: String { self == .and ? "type = 'erro' AND user_id < 2000" : "user_id BETWEEN 1 AND 3000" }
}

private struct BitmapFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var path = HeapPath.index

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Path", "Caminho"), selection: $path, options: HeapPath.allCases.map { ($0, name($0)) })
            LiveSQL("SELECT * FROM events\nWHERE \(path.condition)", reserving: HeapPath.allCases.map { "SELECT * FROM events\nWHERE \($0.condition)" })
            FigureSteps(notes: notes) { HeapStage(path: path, step: $0) }.id(path)
        }
    }

    private func name(_ path: HeapPath) -> String {
        switch path {
        case .index: "Index Scan"
        case .bitmap: "Bitmap"
        case .small: "work_mem 64 kB"
        case .and: "BitmapAnd"
        case .seq: "Seq Scan"
        }
    }

    private var notes: [String] {
        switch path {
        case .index: [
            lang.t("The index delivers the 30,000 rows in the order of the users. For each one, the `Index Scan` goes to its page right away.",
                   "O índice entrega as 30.000 linhas na ordem dos usuários. Para cada uma, o `Index Scan` vai à página dela na hora."),
            lang.t("The ten rows of user 1 are on ten pages, spread from the start of the file to the end.",
                   "As dez linhas do usuário 1 estão em dez páginas, espalhadas do começo ao fim do arquivo."),
            lang.t("For user 2, it goes back to the start and crosses the whole file again. There are 2,998 users to go.",
                   "Para o usuário 2, ele volta ao começo e atravessa o arquivo todo de novo. Ainda faltam 2.998 usuários."),
            lang.t("At the end there were **30,000 visits to 1,525 pages**: each page was asked for about 20 times.",
                   "No fim, foram **30.000 visitas a 1.525 páginas**: cada página foi pedida umas 20 vezes."),
        ]
        case .bitmap: [
            lang.t("The same 30,000 rows. The table is not visited yet: first the index is read to the end.",
                   "As mesmas 30.000 linhas. A tabela ainda não é visitada: primeiro o índice é lido até o fim."),
            lang.t("The `Bitmap Index Scan` notes, for each page, the positions of the rows that match. Nothing was read from the table.",
                   "O `Bitmap Index Scan` anota, em cada página, as posições das linhas que servem. Nada foi lido da tabela."),
            lang.t("The `Bitmap Heap Scan` goes through the marked pages in the order of the file, taking all the rows of each one at once.",
                   "O `Bitmap Heap Scan` percorre as páginas marcadas na ordem do arquivo, e tira de cada uma todas as linhas de uma vez."),
            lang.t("**1,525 visits** instead of 30,000. The price: the rows come out in the order of the file, and the first one only after the whole bitmap is ready.",
                   "**1.525 visitas** em vez de 30.000. O preço: as linhas saem na ordem do arquivo, e a primeira só depois de o bitmap inteiro ficar pronto."),
        ]
        case .small: [
            lang.t("The same query with `work_mem = 64kB`. The bitmap with all the positions does not fit.",
                   "A mesma consulta com `work_mem = 64kB`. O bitmap com todas as posições não cabe."),
            lang.t("To free memory, it forgets the positions on 522 pages and keeps only “there is something here”: they became *lossy*. The server does not say which ones; here they are spread evenly.",
                   "Para liberar memória, ele esquece as posições em 522 páginas e guarda só “tem alguma coisa aqui”: elas ficaram *lossy*. O servidor não diz quais; aqui elas estão espalhadas por igual."),
            lang.t("On an exact page, it goes straight to the rows. On a lossy one, it checks the condition again on every row: the `Recheck Cond`.",
                   "Numa página exata, ele vai direto às linhas. Numa lossy, confere a condição de novo em todas: é o `Recheck Cond`."),
            lang.t("The pages are the same **1,525**. What grew is the work inside them: 58,218 rows checked and thrown away.",
                   "As páginas são as mesmas **1.525**. O que cresceu foi o trabalho dentro delas: 58.218 linhas conferidas e jogadas fora."),
        ]
        case .and: [
            lang.t("Two conditions, and a one-column index for each.", "Duas condições, e um índice de uma coluna para cada."),
            lang.t("The first index marks the errors: 1,000 rows on 200 pages.", "O primeiro índice marca os erros: 1.000 linhas em 200 páginas."),
            lang.t("The second one marks the users below 2000: 19,990 rows, and every page has one.", "O segundo marca os usuários abaixo de 2000: 19.990 linhas, e toda página tem alguma."),
            lang.t("The `BitmapAnd` keeps the positions that are in both maps: 100 rows, on **100 pages**. Only those are visited.", "O `BitmapAnd` fica com as posições que estão nos dois mapas: 100 linhas, em **100 páginas**. Só elas são visitadas."),
        ]
        case .seq: [
            lang.t("No index: the file is read from start to end.", "Sem índice: o arquivo é lido do começo ao fim."),
            lang.t("Each page is read once, in order, and every row in it is compared.", "Cada página é lida uma vez, em ordem, e todas as linhas dela são comparadas."),
            lang.t("The order is the best possible for the disk. The work is in comparing the rows that don't match.", "A ordem é a melhor possível para o disco. O trabalho está em comparar as linhas que não servem."),
            lang.t("The same **1,525 pages** as the bitmap, and 170,000 rows thrown away. That is why the planner compares the two so closely.", "As mesmas **1.525 páginas** do bitmap, e 170.000 linhas jogadas fora. Por isso a disputa entre os dois é apertada para o planner."),
        ]
        }
    }
}

private struct HeapStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let path: HeapPath
    let step: Int

    private nonisolated static let columns = 61
    private static let pages = EventsTable.shared.pageCount
    private static let first = [HeapVisits.pages(ofUser: 1), HeapVisits.pages(ofUser: 2)]

    /// The page shown up close: the Index Scan's first visit, or the first one left in `BitmapAnd`.
    private var close: Int { path == .and ? HeapVisits.both.firstIndex { $0 > 0 }! : Self.first[0][0] }

    var body: some View {
        VStack(spacing: 14) {
            SideBySide(minimum: 620, spacing: 22, alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(lang.t("the table, \(lang.number(Self.pages)) pages, in the order of the file", "a tabela, \(lang.number(Self.pages)) páginas, na ordem do arquivo"))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(AccessInk.table).fixedSize(horizontal: false, vertical: true)
                    grid
                }
                sheet
            }
            ScoreRow {
                ScoreTile(lang.number(visits), lang.t("visits to the table", "visitas à tabela"), tint: visits > Self.pages ? AccessInk.wasted : AccessInk.table, lit: visits > 0, minimum: 88)
                ScoreTile(lang.number(kept), lang.t("rows that match", "linhas que servem"), tint: AccessInk.kept, lit: kept > 0, minimum: 88)
                ScoreTile(lang.number(thrown), lang.t("rows thrown away", "linhas descartadas"), tint: AccessInk.wasted, lit: thrown > 0, minimum: 88)
            }
        }
    }

    /// How far the in-order read has gone, by page.
    private var swept: Int {
        switch path {
        case .index: 0
        case .bitmap, .small: [0, 0, 760, Self.pages][step]
        case .and: step == 3 ? Self.pages : 0
        case .seq: [0, 420, 1000, Self.pages][step]
        }
    }

    private var visits: Int {
        switch path {
        case .index: [0, 10, 20, HeapVisits.rows][step]
        case .and: step == 3 ? 100 : 0
        default: swept
        }
    }

    private var kept: Int {
        switch path {
        case .index: visits
        case .and: step == 3 ? 100 : 0
        default: HeapVisits.marked.prefix(swept).reduce(0, +)
        }
    }

    private var thrown: Int {
        switch path {
        case .small:
            // The total is the measured one; midway, the share of the pages already read.
            step == 3 ? HeapVisits.recheck : HeapVisits.vague.filter { $0 < swept }.reduce(0) { $0 + EventsTable.shared.rows(in: $1).count - HeapVisits.marked[$1] }
        case .seq: swept == 0 ? 0 : EventsTable.shared.rows(in: swept - 1).upperBound - kept
        default: 0
        }
    }

    private var grid: some View {
        Canvas { context, size in
            let side = size.width / CGFloat(Self.columns)
            func box(_ page: Int) -> CGRect { CGRect(x: CGFloat(page % Self.columns) * side, y: CGFloat(page / Self.columns) * side, width: side - 1, height: side - 1) }
            for page in 0..<Self.pages {
                let (tint, marked) = paint(page)
                context.fill(Path(roundedRect: box(page), cornerRadius: 1), with: .color(tint))
                // Marked in the bitmap and not yet read: only the outline.
                if marked { context.stroke(Path(box(page).insetBy(dx: 0.5, dy: 0.5)), with: .color(AccessInk.bitmapScan), lineWidth: 1) }
            }
            guard path == .index, step == 1 || step == 2 else { return }
            for (user, stops) in Self.first.prefix(step).enumerated() {
                let points = stops.map { CGPoint(x: box($0).midX, y: box($0).midY) }, now = user == step - 1
                if user == 1, let from = Self.first[0].last {
                    context.stroke(Path { $0.move(to: CGPoint(x: box(from).midX, y: box(from).midY)); $0.addLine(to: points[0]) }, with: .color(AccessInk.now), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
                context.stroke(Path { $0.addLines(points) }, with: .color(AccessInk.now.opacity(now ? 0.9 : 0.35)), lineWidth: 1.5)
                for (i, point) in points.enumerated() {
                    let r = i == 0 && now ? 4.5 : 3.0
                    context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)), with: .color(AccessInk.now.opacity(now ? 1 : 0.5)))
                }
            }
        }
        .aspectRatio(CGFloat(Self.columns) / CGFloat(Self.pages / Self.columns), contentMode: .fit)
        .frame(maxWidth: 480 * scale.figureScale)
        .accessibilityHidden(true)
    }

    private func paint(_ page: Int) -> (Color, marked: Bool) {
        let idle = AccessInk.table.opacity(0.2)
        switch path {
        case .index: return (step == 3 ? AccessInk.wasted.opacity(0.7) : idle, false)
        case .seq: return (page < swept ? AccessInk.kept.opacity(0.75) : idle, false)
        case .bitmap, .small:
            let vague = path == .small && HeapVisits.vague.contains(page)
            if page < swept { return ((vague ? AccessInk.wasted : AccessInk.kept).opacity(0.75), false) }
            guard step > 0 else { return (idle, false) }
            return (vague ? AccessInk.now.opacity(0.75) : AccessInk.bitmapScan.opacity(0.3), !vague)
        case .and:
            let count = [0, HeapVisits.errors[page], HeapVisits.lowUsers[page], HeapVisits.both[page]][step]
            guard count > 0 else { return (idle, false) }
            return step == 3 ? (AccessInk.kept, false) : (AccessInk.bitmapScan.opacity(0.3), true)
        }
    }

    /// A page up close, with what is known about its rows.
    private var sheet: some View {
        let ids = EventsTable.shared.rows(in: close)
        func positions(_ fits: (Int) -> Bool) -> Set<Int> { Set(ids.filter(fits).map { $0 - ids.lowerBound + 1 }) }
        let vague = path == .small && step > 0
        let lit: Set<Int> = switch path {
        case .index: step == 0 ? [] : step == 3 ? positions { HeapVisits.users.contains(EventsTable.user($0)) } : positions { EventsTable.user($0) == 1 }
        case .bitmap: step == 0 ? [] : positions { HeapVisits.users.contains(EventsTable.user($0)) }
        case .small: step < 2 ? [] : positions { HeapVisits.users.contains(EventsTable.user($0)) }
        case .and: [[], positions { EventsTable.kind($0) == .erro }, positions { EventsTable.user($0) < 2000 }, positions { EventsTable.kind($0) == .erro && EventsTable.user($0) < 2000 }][step]
        case .seq: step == 0 ? [] : positions { HeapVisits.users.contains(EventsTable.user($0)) }
        }
        let caption = switch path {
        case .index: [lang.t("not visited yet", "ainda não visitada"), lang.t("one row, and it leaves", "uma linha, e vai embora"), lang.t("one row, and it leaves", "uma linha, e vai embora"), lang.t("20 visits, one per row", "20 visitas, uma por linha")][step]
        case .bitmap: [lang.t("no notes yet", "nada anotado"), lang.t("20 positions noted", "20 posições anotadas"), lang.t("20 rows in one visit", "20 linhas numa visita"), lang.t("20 rows in one visit", "20 linhas numa visita")][step]
        case .small: [lang.t("no notes yet", "nada anotado"), lang.t("lossy: only the page", "lossy: só a página"), lang.t("\(ids.count) rows checked again", "\(ids.count) linhas conferidas"), lang.t("\(ids.count) rows checked again", "\(ids.count) linhas conferidas")][step]
        case .and: [lang.t("no notes yet", "nada anotado"), lang.t("5 errors", "5 erros"), lang.t("\(lit.count) users", "\(lit.count) usuários"), lang.t("\(lit.count) in both maps", "\(lit.count) nos dois mapas")][step]
        case .seq: step == 0 ? lang.t("not read yet", "ainda não lida") : lang.t("\(ids.count) rows compared", "\(ids.count) linhas comparadas")
        }
        return VStack(spacing: 6) {
            RowSheet(title: lang.t("page \(close) up close", "página \(close) de perto"), rows: ids.count, lit: nil, others: lit, tint: vague ? AccessInk.now : AccessInk.table, columns: 12, cell: 9)
            ZStack {
                Text(verbatim: "000 linhas conferidas").hidden()
                Text(caption)
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: The BRIN ranges

private struct BrinFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var column = BrinSummary.Column.created
    /// The first day of the requested week, counting from January 1, and the first of the 500
    /// requested users.
    @State private var day = 59.0
    @State private var user = 4000.0

    private static let summaries = Dictionary(uniqueKeysWithValues: BrinSummary.Column.allCases.map { ($0, BrinSummary($0)) })
    private static let minutesPerDay = 1440

    private var firstDay: Int { Int((photographed.map { [59, 90, 200][$0 % 3] } ?? day).rounded()) }
    private var firstUser: Int { Int((user / 500).rounded()) * 500 + 1 }
    private var asked: Range<Int> { column == .created ? firstDay * Self.minutesPerDay..<(firstDay + 7) * Self.minutesPerDay : firstUser..<firstUser + 500 }
    /// The values that fit in the drawing's width.
    private var domain: ClosedRange<Double> { column == .created ? 0...Double(EventsTable.rows * 2) : 0...Double(EventsTable.users) }

    var body: some View {
        let summary = Self.summaries[column]!, reading = summary.reading(asked)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Column", "Coluna"), selection: $column, options: BrinSummary.Column.allCases.map { ($0, $0.rawValue) })
            LiveSQL(command, reserving: ["WHERE created_at >= '2025-00-00'\n  AND created_at < '2025-00-00'"])
            ranges(summary, reading)
            ValueSlider(label: column == .created ? lang.t("week starting", "semana de") : lang.t("users from", "usuários de"), value: column == .created ? $day : $user,
                        range: column == .created ? 0...270 : 0...19_500, text: column == .created ? lang.shortDay(firstDay) : lang.number(firstUser))
            ScoreRow {
                ScoreTile("\(reading.blocks.count)/\(summary.blocks.count)", lang.t("ranges read", "faixas lidas"), tint: reading.blocks.count == summary.blocks.count ? AccessInk.wasted : AccessInk.kept, minimum: 72)
                ScoreTile(lang.number(reading.pages), lang.t("pages", "páginas"), tint: AccessInk.table, minimum: 72)
                ScoreTile(lang.number(reading.rows), lang.t("rows found", "linhas achadas"), tint: AccessInk.kept, minimum: 72)
                ScoreTile(lang.number(reading.discarded), lang.t("thrown away", "jogadas fora"), tint: AccessInk.wasted, minimum: 72)
            }
            FigureNote(note(column), reserving: BrinSummary.Column.allCases.map(note), lines: .center).frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 660 * scale.figureScale)
        .animation(.snappy, value: column)
    }

    private var command: String {
        column == .created ? "WHERE created_at >= '\(CourseDay.iso(firstDay))'\n  AND created_at < '\(CourseDay.iso(firstDay + 7))'" : "WHERE user_id\n  BETWEEN \(firstUser) AND \(firstUser + 499)"
    }

    private func note(_ column: BrinSummary.Column) -> String {
        column == .created
            ? lang.t("The file follows the dates, and each range covers its own three weeks or so. The ones that don't touch the week are out without being opened; the others are read whole, and the rows are checked one by one.",
                     "O arquivo acompanha as datas, e cada faixa cobre as suas três semanas e pouco. As que não tocam a semana saem sem serem abertas; as outras são lidas inteiras, e as linhas, conferidas uma a uma.")
            : lang.t("Every range goes from the first users to the last. The summary is true and says nothing: no range can be ruled out, and the planner ignores this index.",
                     "Toda faixa vai dos primeiros usuários aos últimos. O resumo é verdadeiro e não diz nada: nenhuma faixa pode ser descartada, e o planner ignora este índice.")
    }

    /// One line per range of the file, from top to bottom; horizontally, from the smallest to the
    /// largest value it holds.
    private func ranges(_ summary: BrinSummary, _ reading: BrinSummary.Reading) -> some View {
        let read = reading.blocks.count == summary.blocks.count ? AccessInk.wasted : AccessInk.kept
        let s = scale.figureScale, row = 17 * s, font = Theme.scaled(10.5, scale: scale, maxFactor: 1.4)
        return VStack(alignment: .leading, spacing: 5) {
            Text(lang.t("each row is 128 pages of the file; the bar goes from the lowest value in them to the highest", "cada linha são 128 páginas do arquivo; a barra vai do menor valor que elas têm ao maior"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(summary.blocks.indices, id: \.self) { i in
                        Text(verbatim: "\(summary.blocks[i].pages.lowerBound)–\(summary.blocks[i].pages.upperBound - 1)")
                            .font(font.monospacedDigit()).foregroundStyle(reading.blocks.contains(i) ? Theme.text : Theme.tertiary).frame(height: row)
                    }
                }
                .fixedSize()
                GeometryReader { proxy in
                    let unit = proxy.size.width / domain.upperBound
                    ZStack(alignment: .topLeading) {
                        Rectangle().fill(AccessInk.now.opacity(0.22)).frame(width: max(CGFloat(asked.count) * unit, 3), height: row * CGFloat(summary.blocks.count)).offset(x: CGFloat(asked.lowerBound) * unit)
                        ForEach(summary.blocks.indices, id: \.self) { i in
                            let block = summary.blocks[i], hit = reading.blocks.contains(i)
                            RoundedRectangle(cornerRadius: 3).fill(hit ? read.opacity(0.75) : AccessInk.table.opacity(0.22))
                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(hit ? read : AccessInk.table.opacity(0.45)))
                                .frame(width: CGFloat(block.high - block.low) * unit, height: row - 4).offset(x: CGFloat(block.low) * unit, y: CGFloat(i) * row + 2)
                        }
                        Rectangle().strokeBorder(AccessInk.now, lineWidth: 1).frame(width: max(CGFloat(asked.count) * unit, 3), height: row * CGFloat(summary.blocks.count)).offset(x: CGFloat(asked.lowerBound) * unit)
                    }
                }
                .frame(height: row * CGFloat(summary.blocks.count))
            }
            HStack {
                Text(column == .created ? lang.shortDay(0) : "1")
                Spacer()
                Text(lang.t("what the query asks for", "o que a consulta pede")).foregroundStyle(AccessInk.now)
                Spacer()
                Text(column == .created ? lang.shortDay(277) : lang.number(EventsTable.users))
            }
            .font(font).foregroundStyle(Theme.secondary)
            .padding(.leading, 66 * s)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(reading.blocks.count) of \(summary.blocks.count) ranges touch what the query asks for", "\(reading.blocks.count) de \(summary.blocks.count) faixas tocam o que a consulta pede"))
    }
}
