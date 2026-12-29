import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 16: ler um plano, e três lugares onde o trabalho se repete sem aparecer.
enum C16WorkFigures: String, FigureGroup {
    case planReading = "plan-reading"
    case nPlusOne = "n-plus-one-lanes"
    case foreignKeyCheck = "fk-check-per-row"
    case topN = "topn-walks-the-index"

    var body: some View {
        switch self {
        case .planReading: PlanReadingFigure()
        case .nPlusOne: RoundTripsFigure()
        case .foreignKeyCheck: ParentDeleteFigure()
        case .topN: TopNFigure()
        }
    }
}

private extension AppLanguage {
    /// Um tempo em milissegundos, ou em segundos quando passa de mil.
    func duration(_ ms: Double) -> String {
        ms >= 1000 ? fraction(ms / 1000) + " s" : fraction(ms, digits: ms < 1 ? 2 : ms < 10 ? 1 : 0) + " ms"
    }
}

// MARK: Os quatro números

private struct PlanReadingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var indexed = false

    var body: some View {
        let plan = indexed ? ReportPlan.after : .before
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Plan", "Plano"), selection: $indexed, options: [(false, lang.t("before the index", "antes do índice")), (true, lang.t("after it", "depois dele"))])
            FigureSteps(notes: notes) { step in
                let question = ReportPlan.Question(rawValue: step)!
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(plan.lines) { line($0, lit: $0.answers.contains(question)) }
                    }
                    .frame(maxWidth: 470 * scale.figureScale, alignment: .leading)
                    ViewThatFits(in: .horizontal) {
                        ScoreRow { time(plan, question); pages(plan, question) }.fixedSize()
                        VStack(spacing: 8) {
                            ScoreRow { time(plan, question) }
                            ScoreRow { pages(plan, question) }
                        }
                    }
                }
            }
        }
    }

    private var tint: Color { indexed ? AccessInk.kept : AccessInk.now }

    @ViewBuilder private func time(_ plan: ReportPlan, _ question: ReportPlan.Question) -> some View {
        ScoreTile(lang.duration(plan.milliseconds), lang.t("time", "tempo"), tint: tint, lit: question == .time, minimum: 104)
        ScoreTile(lang.grouped(plan.discarded), lang.t("discarded", "jogadas fora"), tint: tint, lit: question == .waste, minimum: 104)
    }

    @ViewBuilder private func pages(_ plan: ReportPlan, _ question: ReportPlan.Question) -> some View {
        ScoreTile(lang.grouped(plan.pages), lang.t("pages", "páginas"), tint: tint, lit: question == .buffers, minimum: 104)
        ScoreTile("\(plan.estimated) / \(plan.found)", lang.t("estimated / real", "estimado / real"), tint: tint, lit: question == .estimate, minimum: 104)
    }

    private func line(_ line: ReportPlan.Line, lit: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(line.text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: line.depth == 0 ? .bold : .regular, design: .monospaced))
            .foregroundStyle(lit ? Theme.text : Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(lit ? 0.2 : 0), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.9 : 0)))
            .padding(.leading, CGFloat(line.depth) * 18 * scale.figureScale)
    }

    private var notes: [String] {
        indexed ? [
            lang.t("**Where is the time?** The whole report now takes 0.16 ms, thirty times less.", "**Onde está o tempo?** O relatório inteiro leva agora 0,16 ms, trinta vezes menos."),
            lang.t("**What was read for nothing?** No line with `Rows Removed by Filter`: the index already delivered only the 104.", "**O que foi lido para nada?** Não há linha de `Rows Removed by Filter`: o índice já entregou só as 104."),
            lang.t("**How many pages?** 2 from the index and 104 from the table, one for each row, because the rows are scattered.", "**Quantas páginas?** 2 do índice e 104 da tabela, uma por linha, porque as linhas estão espalhadas."),
            lang.t("**Does the estimate match?** 105 against 104, as before. The change was in the path, not in what the planner knew.", "**A estimativa bate?** 105 contra 104, como antes. O que mudou foi o caminho, não o que o planner sabia."),
        ] : [
            lang.t("**Where is the time?** There is only one node, and it finishes at 5.3 ms. It's what has to change.", "**Onde está o tempo?** Só há um nó, e ele termina em 5,3 ms. É ele que precisa mudar."),
            lang.t("**What was read for nothing?** 119,896 rows discarded to return 104: the signature of a missing index.", "**O que foi lido para nada?** 119.896 linhas descartadas para devolver 104: a assinatura de um índice faltando."),
            lang.t("**How many pages?** 1,023, the whole table. It's the number to compare later, because it doesn't depend on how busy the machine is.", "**Quantas páginas?** 1.023, a tabela inteira. É o número a comparar depois, porque não depende de a máquina estar ocupada."),
            lang.t("**Does the estimate match?** 105 against 104. The planner knew there were few rows: it lacked a path, not information.", "**A estimativa bate?** 105 contra 104. O planner sabia que eram poucas linhas: faltava caminho, não informação."),
        ]
    }
}

// MARK: As idas e voltas

private struct RoundTripsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var way = RoundTrips.Way.loop
    @State private var users = 2000
    @State private var trip = 1.0

    var body: some View {
        let load = RoundTrips.all.first { $0.users == users }!, slowest = RoundTrips.Way.allCases.map { load.total($0, trip: trip) }.max()!
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How to fetch", "Como buscar"), selection: $way, options: RoundTrips.Way.allCases.map { ($0, name($0)) })
            PickerRow {
                NamedPicker(label: lang.t("Users", "Usuários"), selection: $users, options: RoundTrips.all.map { ($0.users, lang.grouped($0.users)) })
                NamedPicker(label: lang.t("Round trip", "Ida e volta"), selection: $trip, options: [(0.1, lang.fraction(0.1) + " ms"), (1, "1 ms"), (20, "20 ms")])
            }
            lanes(way, load).id(way)
            VStack(spacing: 7) {
                ForEach(RoundTrips.Way.allCases, id: \.self) { bar($0, load, slowest) }
                HStack(spacing: 16) {
                    key(AccessInk.now, lang.t("waiting for the network", "esperando a rede"))
                    key(AccessInk.table, lang.t("working in the database", "trabalhando no banco"))
                }
                .padding(.top, 2)
            }
            FigureNote(note(way, load), reserving: RoundTrips.Way.allCases.map { note($0, RoundTrips.all.last!) }, lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
        .animation(.snappy, value: users)
        .animation(.snappy, value: trip)
    }

    private func name(_ way: RoundTrips.Way) -> String {
        switch way {
        case .loop: lang.t("one at a time", "um por vez")
        case .batch: lang.t("batch", "lote")
        case .join: "join"
        }
    }

    private func lanes(_ way: RoundTrips.Way, _ load: RoundTrips) -> some View {
        let count = lang.grouped(load.users), app = 0, database = 1
        let list = [LaneEvent.message(0, from: app, to: database, lang.t("the users of BA?", "os usuários da BA?")), .message(1, from: database, to: app, "\(count) ids")]
        let events: [LaneEvent] = switch way {
        case .loop:
            list + [
                .message(2, from: app, to: database, "usuario_id = 1", tint: AccessInk.now), .message(3, from: database, to: app, lang.t("1 row", "1 linha"), tint: AccessInk.now),
                .message(4, from: app, to: database, "usuario_id = 11", tint: AccessInk.now), .message(5, from: database, to: app, lang.t("1 row", "1 linha"), detail: lang.t("and \(lang.grouped(load.users - 2)) more like this", "e mais \(lang.grouped(load.users - 2)) assim"), tint: AccessInk.now),
            ]
        case .batch:
            list + [.message(2, from: app, to: database, "usuario_id = ANY('{1,11,…}')", tint: AccessInk.kept), .message(3, from: database, to: app, lang.t("\(count) rows", "\(count) linhas"), tint: AccessInk.kept)]
        case .join:
            [.message(0, from: app, to: database, lang.t("users JOIN sales, GROUP BY", "usuarios JOIN vendas, GROUP BY"), tint: AccessInk.kept), .message(1, from: database, to: app, lang.t("\(count) rows", "\(count) linhas"), tint: AccessInk.kept)]
        }
        return LaneDiagram(lanes: [lang.t("application", "aplicação"), lang.t("database", "banco")], events: events)
            .frame(maxWidth: 520 * scale.figureScale)
    }

    private func bar(_ way: RoundTrips.Way, _ load: RoundTrips, _ slowest: Double) -> some View {
        let s = scale.figureScale, font = Theme.scaled(12, scale: scale, maxFactor: 1.4), on = way == self.way
        return HStack(spacing: 10) {
            Text(name(way)).font(font.weight(on ? .semibold : .regular)).foregroundStyle(on ? Theme.text : Theme.secondary).frame(width: 84 * s, alignment: .trailing)
            GeometryReader { proxy in
                let unit = proxy.size.width / slowest
                HStack(spacing: 0) {
                    Rectangle().fill(AccessInk.now).frame(width: max(load.network(way, trip: trip) * unit, 1.5))
                    Rectangle().fill(AccessInk.table).frame(width: max(load.database(way) * unit, 1.5))
                }
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .opacity(on ? 1 : 0.5)
            }
            .frame(height: 15 * s)
            Text(lang.duration(load.total(way, trip: trip))).font(font.weight(.semibold).monospacedDigit()).foregroundStyle(on ? Theme.text : Theme.secondary).frame(width: 58 * s, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(name(way)): \(lang.duration(load.network(way, trip: trip))) of network, \(lang.duration(load.database(way))) in the database", "\(name(way)): \(lang.duration(load.network(way, trip: trip))) de rede, \(lang.duration(load.database(way))) no banco"))
    }

    private func key(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 10, height: 10)
            Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
    }

    private func note(_ way: RoundTrips.Way, _ load: RoundTrips) -> String {
        let work = lang.duration(load.database(way)), trips = lang.grouped(load.trips(way))
        return switch way {
        case .loop:
            lang.t("The database answers all \(lang.grouped(load.users)) queries in \(work). The rest is the network: **\(trips) round trips, one after the other**.",
                   "O banco responde às \(lang.grouped(load.users)) consultas em \(work). O resto é a rede: **\(trips) idas e voltas, uma depois da outra**.")
        case .batch:
            lang.t("Two round trips, for 10 users or for 2,000: one for the ids and another for everybody's sales. The database takes \(work).",
                   "Duas idas e voltas, para 10 usuários ou para 2.000: uma para os ids e outra para as vendas de todos. O banco leva \(work).")
        case .join:
            lang.t("One round trip. The database takes \(work): it may work more than in the batch, and it still pays off, because **what weighs is the number of trips**.",
                   "Uma ida e volta. O banco leva \(work): pode trabalhar mais que no lote, e ainda assim compensa, porque **o que pesa é o número de idas**.")
        }
    }
}

// MARK: A verificação da chave estrangeira

private struct ParentDeleteFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var indexed = false
    @State private var place = 1.0

    private var index: Int { photographed.map { [1, 4, 0][$0 % 3] } ?? Int(place.rounded()) }

    var body: some View {
        let delete = ParentDelete.all[index], tint = indexed ? AccessInk.kept : AccessInk.wasted
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Index on the child", "Índice na filha"), selection: $indexed, options: [(false, lang.t("no index on usuario_id", "sem índice em usuario_id")), (true, lang.t("with the index", "com o índice"))])
            QueryText("DELETE FROM usuarios WHERE id > \(SalesTable.users - delete.rows)", reserving: ["DELETE FROM usuarios WHERE id > 19990"])
            Abreast(minimum: 600, spacing: 18, alignment: .top) {
                plan(delete, tint)
                checks(delete, tint)
            }
            ValueSlider(label: lang.t("users deleted", "usuários apagados"), value: Binding { Double(index) } set: { place = $0 }, range: 0...Double(ParentDelete.all.count - 1), text: lang.grouped(delete.rows))
            FigureNote(note(indexed), reserving: [note(false), note(true)], lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 700 * scale.figureScale)
        .animation(.snappy, value: indexed)
        .animation(.snappy, value: index)
    }

    private func plan(_ delete: ParentDelete, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            caption(lang.t("what the plan shows", "o que o plano mostra"))
            node("Delete on usuarios", lang.duration(delete.own), AccessInk.table)
            node("Index Scan using usuarios_pkey", nil, AccessInk.table).padding(.leading, 18 * scale.figureScale)
            caption(lang.t("outside the tree, at the end", "fora da árvore, no fim")).padding(.top, 6)
            node("Trigger … vendas_usuario_id_fkey", lang.duration(delete.trigger(indexed: indexed)), tint, lit: true)
        }
        .frame(maxWidth: 350 * scale.figureScale)
    }

    private func node(_ text: String, _ time: String?, _ tint: Color, lit: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous), size = 11.5
        return HStack(spacing: 8) {
            Text(text).font(Theme.scaled(size, scale: scale, maxFactor: 1.35, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            if let time {
                Text(time).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35, weight: .bold).monospacedDigit()).foregroundStyle(lit ? tint : Theme.text).contentTransition(.numericText()).fixedSize()
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(tint.opacity(lit ? 0.16 : 0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.4), lineWidth: lit ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func checks(_ delete: ParentDelete, _ tint: Color) -> some View {
        let shown = min(delete.rows, 6), font = Theme.scaled(11.5, scale: scale, maxFactor: 1.35), each = ParentDelete.pagesPerCheck(indexed: indexed)
        return VStack(alignment: .leading, spacing: 6) {
            caption(indexed ? lang.t("one search in the index of vendas per user", "uma busca no índice de vendas por usuário") : lang.t("one scan of the whole vendas per user", "uma varredura de vendas inteira por usuário"))
            ForEach(0..<6, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(verbatim: "\(SalesTable.users - delete.rows + 1 + i)").font(font.monospacedDigit()).foregroundStyle(Theme.secondary).fixedSize()
                    Ribbon(count: SalesTable.pages, tint: indexed ? AccessInk.index : AccessInk.table, marks: [.init(range: 0..<each, tint: tint.opacity(indexed ? 1 : 0.6))], height: 12)
                }
                .opacity(i < shown ? 1 : 0)
            }
            Text(lang.t("\(lang.grouped(delete.rows)) × \(lang.grouped(each)) = \(lang.grouped(delete.rows * each)) pages", "\(lang.grouped(delete.rows)) × \(lang.grouped(each)) = \(lang.grouped(delete.rows * each)) páginas"))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(tint).contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ indexed: Bool) -> String {
        indexed
            ? lang.t("With an index on `vendas (usuario_id)`, each check goes down to a leaf, finds nothing and ends. **The plan is the same; the trigger's time is what changed.**",
                     "Com um índice em `vendas (usuario_id)`, cada verificação desce até uma folha, não acha nada e termina. **O plano é o mesmo; o que mudou foi o tempo do gatilho.**")
            : lang.t("For each user deleted, the foreign key asks: is there any sale of this one? Without an index, **the answer is only certain after reading the whole table**.",
                     "Para cada usuário apagado, a chave estrangeira pergunta: há alguma venda deste? Sem índice, **só dá para ter certeza lendo a tabela inteira**.")
    }
}

// MARK: O LIMIT com filtro

private struct TopNFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var example = FilteredTopN.Case.rare
    @State private var limit = 10.0

    private static let cases = Dictionary(uniqueKeysWithValues: FilteredTopN.Case.allCases.map { ($0, FilteredTopN($0)) })

    private var count: Int { photographed.map { [10, 30, 1][$0 % 3] } ?? Int(limit.rounded()) }

    var body: some View {
        let top = Self.cases[example]!, walked = top.walked(limit: count), bet = top.expected(limit: count), bad = example != .rightIndex
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Example", "Exemplo"), selection: $example, options: [
                (.rare, lang.t("rare filter", "filtro raro")), (.atTheEnd, lang.t("all at the end", "todas no fim")), (.rightIndex, lang.t("the right index", "o índice certo")),
            ])
            QueryText(query(example, count), reserving: FilteredTopN.Case.allCases.map { query($0, 30) })
            strip(top, walked, bet, bad)
            ValueSlider(label: "LIMIT", value: Binding { Double(count) } set: { limit = $0 }, range: 1...30, text: "\(count)")
            ScoreRow {
                ScoreTile(lang.grouped(bet), lang.t("entries, if spread evenly", "entradas, se espalhadas por igual"), tint: AccessInk.bitmapScan)
                ScoreTile(lang.grouped(walked), lang.t("entries walked", "entradas percorridas"), tint: bad ? AccessInk.wasted : AccessInk.kept)
            }
            FigureNote(note(example), reserving: FilteredTopN.Case.allCases.map(note), lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
        .animation(.snappy, value: example)
    }

    private func strip(_ top: FilteredTopN, _ walked: Int, _ bet: Int, _ bad: Bool) -> some View {
        let font = Theme.scaled(11.5, scale: scale, maxFactor: 1.4), count = self.count
        let order = switch example {
        case .rare: lang.t("index on total, from the largest to the smallest", "índice em total, do maior para o menor")
        case .atTheEnd: lang.t("index on criado_em, from the oldest to the newest", "índice em criado_em, da mais velha para a mais nova")
        case .rightIndex: lang.t("index on (canal, status, total), only the partner's canceled ones", "índice em (canal, status, total), só as canceladas do parceiro")
        }
        return VStack(alignment: .leading, spacing: 5) {
            Text(order + ": " + lang.t("\(lang.grouped(top.entries)) entries", "\(lang.grouped(top.entries)) entradas")).font(font).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            Canvas { context, size in
                let unit = size.width / CGFloat(top.entries), band = CGRect(x: 0, y: 7, width: size.width, height: size.height - 14)
                let shape = Path(roundedRect: band, cornerRadius: 3), end = max(CGFloat(walked) * unit, 2)
                context.fill(shape, with: .color(AccessInk.index.opacity(0.13)))
                context.fill(Path(CGRect(x: 0, y: band.minY, width: end, height: band.height)), with: .color((bad ? AccessInk.wasted : AccessInk.kept).opacity(0.3)))
                // Mais de mil pontos viram uma faixa só.
                for (i, position) in top.positions.enumerated() where i < count || top.positions.count < 1000 || i % 20 == 0 {
                    let on = i < count
                    context.fill(Path(CGRect(x: CGFloat(position - 1) * unit, y: band.minY + 3, width: max(unit * 0.6, on ? 2.5 : 1.5), height: band.height - 6)), with: .color(on ? AccessInk.kept : AccessInk.index.opacity(0.7)))
                }
                context.stroke(shape, with: .color(AccessInk.index.opacity(0.5)), lineWidth: 1)
                let mark = min(CGFloat(bet) * unit, size.width - 1)
                context.stroke(Path { $0.move(to: CGPoint(x: mark, y: 0)); $0.addLine(to: CGPoint(x: mark, y: size.height)) }, with: .color(AccessInk.bitmapScan), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            }
            .frame(height: 44 * scale.figureScale)
            .accessibilityHidden(true)
            FlowLayout(spacing: 14) {
                key(AccessInk.kept, lang.t("rows returned", "linhas devolvidas"))
                key(AccessInk.index, lang.t("others that pass the filter", "outras que passam no filtro"))
                key(AccessInk.bitmapScan, lang.t("where the planner bets it stops", "onde o planner aposta que para"))
            }
            .font(font)
        }
    }

    private func key(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 1.5).fill(tint).frame(width: 4, height: 11)
            Text(text).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
    }

    private func query(_ example: FilteredTopN.Case, _ limit: Int) -> String {
        example == .atTheEnd ? "WHERE status = 'pendente'\nORDER BY criado_em LIMIT \(limit)" : "WHERE status = 'cancelada' AND canal = 'parceiro'\nORDER BY total DESC LIMIT \(limit)"
    }

    private func note(_ example: FilteredTopN.Case) -> String {
        switch example {
        case .rare:
            lang.t("104 rows pass, spread along the order. The bet is right, and it's still expensive: **about 1,150 entries for each row returned**, each with a visit to the table.",
                   "Passam 104 linhas, espalhadas pela ordem. A aposta acerta, e ainda assim sai caro: **umas 1.150 entradas para cada linha devolvida**, cada uma com uma visita à tabela.")
        case .atTheEnd:
            lang.t("2,869 rows pass, and the planner expects to find one every 42 entries. They are all from the last days of the year: **it crosses 117,001 entries before the first one**.",
                   "Passam 2.869 linhas, e o planner espera achar uma a cada 42 entradas. São todas dos últimos dias do ano: **ele atravessa 117.001 entradas antes da primeira**.")
        case .rightIndex:
            lang.t("With the equality columns first, the 104 rows are together and already in order of `total`. **It walks exactly what it returns.**",
                   "Com as colunas de igualdade na frente, as 104 estão juntas e já em ordem de `total`. **Anda exatamente o que devolve.**")
        }
    }
}
