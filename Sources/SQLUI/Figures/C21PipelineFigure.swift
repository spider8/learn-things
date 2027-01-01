import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A query goes through the five stages, and the card shows the form it has after each one.
struct PipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var chosen = 0

    var body: some View {
        let journey = QueryJourney.all[chosen]
        VStack(spacing: 14) {
            Menu {
                ForEach(QueryJourney.all.indices, id: \.self) { i in
                    Button(QueryJourney.all[i].sql) { chosen = i }
                }
            } label: {
                HStack(spacing: 8) {
                    FigureSQL(journey.sql)
                    Image(systemName: "chevron.up.chevron.down").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(lang.t("Query", "Consulta"))
            .accessibilityValue(journey.sql)
            FigureSteps(notes: (0..<steps(journey)).map { note(journey, $0) }, tallest: [tallest(journey)], pace: .milliseconds(2400)) { step in
                VStack(spacing: 14) {
                    StationStrip(marks: marks(journey, step), catalog: true)
                    card(journey, step)
                }
            }
            .id(chosen)
        }
    }

    private func steps(_ journey: QueryJourney) -> Int { journey.forms.count + (journey.failure == nil ? 0 : 1) }

    /// The step of the form with the most lines: its height is reserved.
    private func tallest(_ journey: QueryJourney) -> Int {
        let last = journey.forms.indices.max { lines(journey.forms[$0]) < lines(journey.forms[$1]) }!
        // The stage that fails repeats the last form and also shows the message.
        return lines(journey.forms[last]) == lines(journey.forms.last!) ? steps(journey) - 1 : last
    }

    private func lines(_ form: QueryJourney.Form) -> Int {
        switch form {
        case .text: 1
        case .tree(let nodes): nodes.count
        case .rows(let rows, let total): rows.count + (total > rows.count ? 1 : 0)
        }
    }

    private func marks(_ journey: QueryJourney, _ step: Int) -> [StationStrip.Mark] {
        QueryJourney.Station.allCases.map { station in
            station.rawValue + 1 > step ? .ahead : station.rawValue + 1 < step ? .passed : station == journey.stop ? .failed : .here
        }
    }

    // MARK: the card

    private func card(_ journey: QueryJourney, _ step: Int) -> some View {
        let failed = step == journey.forms.count ? journey.failure : nil
        let form = journey.forms[min(step, journey.forms.count - 1)]
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 10) {
            FigureTitle(title(form, step: min(step, journey.forms.count - 1), journey), color: Theme.secondary)
            content(form, journey, failed)
            if let failed {
                Label {
                    Text(verbatim: "\(failed.state) \(failed.message)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "xmark.octagon.fill")
                }
                .foregroundStyle(Theme.fail)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(failed == nil ? Theme.hairline : Theme.fail.opacity(0.6)))
        .frame(maxWidth: 500 * scale.figureScale)
    }

    private func title(_ form: QueryJourney.Form, step: Int, _ journey: QueryJourney) -> String {
        switch step {
        case 0: lang.t("text", "texto")
        case 1: lang.t("syntax tree", "árvore sintática")
        case 2: lang.t("query tree, with the names resolved", "árvore da consulta, com os nomes resolvidos")
        case 3: lang.t("query tree, without views", "árvore da consulta, sem views")
        case 4: lang.t("plan", "plano")
        default:
            if case .rows(_, let total) = form { lang.t(total == 1 ? "1 row" : "\(total) rows", total == 1 ? "1 linha" : "\(total) linhas") } else { "" }
        }
    }

    @ViewBuilder private func content(_ form: QueryJourney.Form, _ journey: QueryJourney, _ failed: QueryJourney.Failure?) -> some View {
        switch form {
        case .text:
            Text(raw(journey.sql, wrong: failed?.word))
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
        case .tree(let nodes):
            OutlineTree(nodes.enumerated().map { i, node in
                OutlineNode(i, depth: node.depth, node.code, note: node.fact.map(describe), tint: i == failed?.node ? Theme.fail : tint(node.kind))
            }, selected: failed?.node.map { [$0] })
        case .rows(let rows, let total):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(rows, id: \.self) { row in
                    Text(row).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.text)
                }
                if total > rows.count { FigureNote(lang.t("and \(total - rows.count) more", "e mais \(total - rows.count)")) }
            }
        }
    }

    private func raw(_ sql: String, wrong: String?) -> AttributedString {
        var text = AttributedString(sql)
        text.foregroundColor = Theme.text
        if let wrong, let range = text.range(of: wrong) {
            text[range].foregroundColor = Theme.fail
            text[range].underlineStyle = .single
        }
        return text
    }

    private func tint(_ kind: QueryJourney.Kind) -> Color? {
        switch kind {
        case .word: nil
        case .structure: TokenPalette.keyword
        case .relation: TokenPalette.type
        case .column: TokenPalette.identifier
        case .constant: TokenPalette.number
        case .op: TokenPalette.op
        }
    }

    private func describe(_ fact: QueryJourney.Fact) -> String {
        switch fact {
        case .role(let name): "`\(name)`"
        case .relation: lang.t("table, by its OID", "tabela, pelo OID")
        case .view: lang.t("view, by its OID", "view, pelo OID")
        case .column(let number, let type): lang.t("column \(number), `\(type)`", "coluna \(number), `\(type)`")
        case .type(let type): "`\(type)`"
        case .rows(let cost, let rows):
            lang.t("cost \(cost), \(rows) \(rows == 1 ? "row" : "rows")", "custo \(cost.replacing(".", with: ",")), \(rows) \(rows == 1 ? "linha" : "linhas")")
        }
    }

    // MARK: text

    private func note(_ journey: QueryJourney, _ step: Int) -> String {
        let last = step == journey.forms.count
        switch (chosen, step) {
        case (_, 0):
            return lang.t("The backend receives only text. Nothing in it is a table or a column yet.",
                          "O backend recebe só texto. Nada ali é tabela ou coluna ainda.")
        case (1, _) where last:
            return lang.t("`FORM` doesn't fit the grammar at that point, and everything stops. Nobody got to ask whether the table exists.",
                          "`FORM` não cabe na gramática naquele ponto, e tudo para. Ninguém chegou a perguntar se a tabela existe.")
        case (2, _) where last:
            return lang.t("With the grammar right, the analyzer looks the name up in the catalog and doesn't find it.",
                          "Com a gramática certa, o analyzer procura o nome no catálogo e não acha.")
        case (3, _) where last:
            return lang.t("`false` doesn't help. To choose the operator, the analyzer converts `'abc'` to `numeric` now, before there is a plan or a row.",
                          "O `false` não ajuda. Para escolher o operador, o analyzer converte `'abc'` em `numeric` agora, antes de haver plano ou linha.")
        case (5, _) where last:
            return lang.t("`1 / 0` depends on no row, so the planner does the math right away. `WHERE false` guarantees that nothing would come out, and it makes no difference.",
                          "`1 / 0` não depende de linha nenhuma, e o planner faz a conta já. O `WHERE false` garante que nada sairia, e não adianta.")
        case (7, _) where last:
            return lang.t("The seventh row has `stock` 0. The same `22012`, now because of a piece of data: with `LIMIT 6` it doesn't happen.",
                          "A sétima linha tem `stock` 0. O mesmo `22012`, agora por causa de um dado: com `LIMIT 6` ele não acontece.")
        case (2, 1):
            return lang.t("The grammar is right, and the parser has no complaints. Whether the table exists is a matter for the next stage.",
                          "A gramática está certa, e o parser não reclama. Se a tabela existe ou não é assunto da próxima etapa.")
        case (3, 1):
            return lang.t("To the parser, `'abc'` is just quoted text. Comparing it with `price` is not its problem.",
                          "Para o parser, `'abc'` é só um texto entre aspas. Comparar com `price` não é problema dele.")
        case (_, 1):
            return lang.t("The parser checks the grammar and builds the tree. The names are still only words: it doesn't look at the catalog.",
                          "O parser confere a gramática e monta a árvore. Os nomes ainda são só palavras: ele não olha o catálogo.")
        case (4, 2):
            return lang.t("A view is a row in `pg_class`, like any table. The analyzer finds it, with its columns, and doesn't open it.",
                          "Uma view é uma linha de `pg_class`, como qualquer tabela. O analyzer a acha, com as colunas dela, e não a abre.")
        case (_, 2):
            return lang.t("The analyzer looks each name up in the catalog. The table becomes an OID, the column a number and a type, and the operator a function.",
                          "O analyzer procura cada nome no catálogo. A tabela vira um OID, a coluna vira um número e um tipo, e o operador vira uma função.")
        case (4, 3):
            return lang.t("The rewriter replaces the view with the query that defines it. That one cited another view, so it does it again: the tree grows.",
                          "O rewriter troca a view pela consulta que a define. Essa citava outra view, e ele troca de novo: a árvore cresce.")
        case (_, 3):
            return lang.t("No view, rule or policy on `products`: the tree leaves as it came in.",
                          "Nenhuma view, regra ou política em `products`: a árvore sai como entrou.")
        case (4, 4):
            return lang.t("The tree shrinks. The planner merges the three queries into one, and each filter goes down to its table.",
                          "A árvore encolhe. O planner junta as três consultas numa só, e cada filtro desce até a sua tabela.")
        case (0, 4):
            return lang.t("The planner compares paths and keeps the cheapest. There are 34 rows on a single page, and reading all of it costs less than using the index.",
                          "O planner compara caminhos e fica com o mais barato. São 34 linhas numa página só, e lê-la inteira custa menos que usar o índice.")
        case (_, 4):
            return lang.t("There is a column inside the division, so it can't be done yet. It goes into the plan, to be calculated for each row.",
                          "A divisão tem uma coluna dentro, e ainda não dá para fazê-la. Ela entra no plano, para ser calculada a cada linha.")
        case (0, _):
            return lang.t("Only now is a page read. The executor finds the row and sends it to the client.",
                          "Só agora uma página é lida. O executor acha a linha e a manda ao cliente.")
        case (4, _):
            return lang.t("Only now are rows read. Eight customers from SP have a delivered order.",
                          "Só agora alguma linha é lida. Oito clientes de SP têm pedido entregue.")
        default:
            return lang.t("`Limit` asked for six rows and stopped. The seventh, with `stock` 0, was never read.",
                          "O `Limit` pediu seis linhas e parou. A sétima, com `stock` 0, nunca foi lida.")
        }
    }
}

/// The five stages in a row, linked by a line, and the catalog below those that consult it.
struct StationStrip: View {
    enum Mark { case ahead, here, passed, failed }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let marks: [Mark]
    var catalog = false
    var choose: ((QueryJourney.Station) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(QueryJourney.Station.allCases, id: \.self) { station in
                    if let choose {
                        Button { choose(station) } label: { stop(station) }
                            .buttonStyle(.plain)
                    } else {
                        stop(station)
                    }
                }
            }
            if catalog { shelf }
        }
        .frame(maxWidth: 500 * scale.figureScale)
    }

    private var side: CGFloat { 34 * scale.figureScale }

    private func stop(_ station: QueryJourney.Station) -> some View {
        let mark = marks[station.rawValue], tint = color(mark)
        return VStack(spacing: 5) {
            ZStack {
                HStack(spacing: 0) {
                    line(station != .parser, lit: mark != .ahead)
                    Color.clear.frame(width: side)
                    line(station != .executor, lit: mark == .passed)
                }
                Circle().fill(tint.opacity(mark == .ahead ? 0.06 : mark == .here || mark == .failed ? 0.3 : 0.14)).frame(width: side, height: side)
                Circle().strokeBorder(tint.opacity(mark == .ahead ? 0.5 : 1), lineWidth: mark == .here || mark == .failed ? 2 : 1).frame(width: side, height: side)
                Image(systemName: mark == .failed ? "xmark" : mark == .passed ? "checkmark" : station.symbol).accessibilityRemoveTraits(.isSelected)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(mark == .ahead ? Theme.secondary : tint)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(height: side)
            Text(station.name)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: mark == .here || mark == .failed ? .semibold : .regular))
                .foregroundStyle(mark == .ahead ? Theme.secondary : mark == .failed ? Theme.fail : Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(station.name)
        .accessibilityValue(value(mark))
        .accessibilityAddTraits(mark == .here ? .isSelected : [])
    }

    private func line(_ shown: Bool, lit: Bool) -> some View {
        Rectangle().fill(shown ? (lit ? Theme.pass : Theme.hairline) : .clear).frame(height: 2)
    }

    private func color(_ mark: Mark) -> Color {
        switch mark {
        case .ahead: Theme.tertiary
        case .here: accent
        case .passed: Theme.pass
        case .failed: Theme.fail
        }
    }

    private func value(_ mark: Mark) -> String {
        switch mark {
        case .ahead: lang.t("not reached", "não alcançada")
        case .here: lang.t("the query is here", "a consulta está aqui")
        case .passed: lang.t("passed", "vencida")
        case .failed: lang.t("fails here", "falha aqui")
        }
    }

    /// The catalog, linked to all stages except the first.
    private var shelf: some View {
        let s = scale.figureScale, active = marks.firstIndex { $0 == .here || $0 == .failed }
        // The executor barely consults it: the link exists, and doesn't light up.
        let lit = active.map { (1...3).contains($0) } ?? false
        return GeometryReader { box in
            let column = box.size.width / CGFloat(marks.count), shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
            ForEach(1..<marks.count, id: \.self) { i in
                Rectangle()
                    .fill(lit && i == active ? TokenPalette.type : Theme.hairline)
                    .frame(width: lit && i == active ? 2 : 1, height: 12 * s)
                    .position(x: column * (CGFloat(i) + 0.5), y: 6 * s)
            }
            Label(lang.t("catalog", "catálogo"), systemImage: "books.vertical")
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .medium))
                .foregroundStyle(lit ? Theme.text : Theme.secondary)
                .frame(width: column * CGFloat(marks.count - 1) - 12, height: 24 * s)
                .background(TokenPalette.type.opacity(lit ? 0.22 : 0.06), in: shape)
                .overlay(shape.strokeBorder(TokenPalette.type.opacity(lit ? 0.8 : 0.3)))
                .position(x: column * (CGFloat(marks.count) + 1) / 2, y: 24 * s)
        }
        .frame(height: 36 * s)
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lit ? lang.t("This stage reads the catalog", "Esta etapa lê o catálogo") : lang.t("The catalog, not used here", "O catálogo, sem uso aqui"))
    }
}

extension QueryJourney.Station {
    var name: String {
        switch self {
        case .parser: "parser"
        case .analyzer: "analyzer"
        case .rewriter: "rewriter"
        case .planner: "planner"
        case .executor: "executor"
        }
    }

    var symbol: String {
        switch self {
        case .parser: "textformat"
        case .analyzer: "magnifyingglass"
        case .rewriter: "arrow.triangle.2.circlepath"
        case .planner: "map"
        case .executor: "play.fill"
        }
    }
}
