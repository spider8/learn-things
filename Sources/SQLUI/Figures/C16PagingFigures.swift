import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 16: a paginação, em profundidade e na virada de uma página para a outra.
enum C16PagingFigures: String, FigureGroup {
    case offsetVsKeyset = "offset-vs-keyset"
    case pageTurn = "page-turn"

    var body: some View {
        switch self {
        case .offsetVsKeyset: DeepPageFigure()
        case .pageTurn: PageTurnFigure()
        }
    }
}

// MARK: A profundidade

private struct DeepPageFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var form = DeepPage.Form.offset
    @State private var place = 4.0

    private var index: Int { photographed.map { [7, 0, 4][$0 % 3] } ?? Int(place.rounded()) }

    var body: some View {
        let page = DeepPage.all[index]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Form of the query", "Forma da consulta"), selection: $form, options: [
                (.offset, "OFFSET"), (.keyset, lang.t("row comparison", "comparação de linhas")), (.expandedOr, lang.t("expanded OR", "OR expandido")),
            ])
            LiveSQL(query(form, page), reserving: DeepPage.Form.allCases.map { query($0, DeepPage.all.last!) })
            strip(page)
            ValueSlider(label: lang.t("page asked for", "página pedida"), value: Binding { Double(index) } set: { place = $0 }, range: 0...Double(DeepPage.all.count - 1), text: lang.number(page.number))
            ScoreRow {
                ScoreTile(lang.number(page.rows(form)), lang.t("rows read", "linhas lidas"), tint: form == .keyset ? AccessInk.kept : AccessInk.wasted)
                ScoreTile(lang.number(DeepPage.size), lang.t("rows returned", "linhas devolvidas"), tint: AccessInk.kept)
                ScoreTile(lang.number(page.pages(form)), lang.t("8 KB pages", "páginas de 8 KB"), tint: form == .keyset ? AccessInk.kept : AccessInk.wasted)
            }
            FigureNote(note(form), reserving: DeepPage.Form.allCases.map(note), lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
        .animation(.snappy, value: form)
        .animation(.snappy, value: index)
    }

    private func strip(_ page: DeepPage) -> some View {
        let font = Theme.scaled(11.5, scale: scale, maxFactor: 1.4), at = CGFloat(page.depth) / CGFloat(SalesTable.rows)
        return VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("index on (created_at, id): 120,000 entries, from the oldest to the newest", "índice em (created_at, id): 120.000 entradas, da mais velha à mais nova"))
                .font(font).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            GeometryReader { proxy in
                // Por onde o scan entra no índice.
                Image(systemName: "arrow.down").font(font.weight(.bold)).foregroundStyle(AccessInk.now)
                    .position(x: min(max((form == .keyset ? at : 0) * proxy.size.width + 2, 6), proxy.size.width - 6), y: proxy.size.height / 2)
            }
            .frame(height: 16 * scale.figureScale)
            Ribbon(count: SalesTable.rows, tint: AccessInk.index, marks: (form == .keyset || page.depth == 0 ? [] : [.init(range: 0..<page.depth, tint: AccessInk.wasted.opacity(0.55))]) + [.init(range: page.depth..<(page.depth + DeepPage.size), tint: AccessInk.kept)], height: 26, least: 4)
            FlowLayout(spacing: 14) {
                legend("arrow.down", AccessInk.now, lang.t("where it enters", "por onde entra"))
                legend("square.fill", AccessInk.wasted, lang.t("read and thrown away", "lidas e jogadas fora"))
                legend("square.fill", AccessInk.kept, lang.t("the page", "a página"))
            }
            .font(font)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Read and thrown away before the page: \(lang.number(page.rows(form) - DeepPage.size)) entries", "Lidas e jogadas fora antes da página: \(lang.number(page.rows(form) - DeepPage.size)) entradas"))
    }

    private func legend(_ symbol: String, _ tint: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).foregroundStyle(tint).imageScale(.small)
            Text(text).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
    }

    private func query(_ form: DeepPage.Form, _ page: DeepPage) -> String {
        switch form {
        case .offset: "ORDER BY created_at, id\nOFFSET \(page.depth) LIMIT 20"
        case .keyset: "WHERE (created_at, id) > ($1, $2)\nORDER BY created_at, id LIMIT 20"
        case .expandedOr: "WHERE created_at > $1 OR (created_at = $1 AND id > $2)\nORDER BY created_at, id LIMIT 20"
        }
    }

    private func note(_ form: DeepPage.Form) -> String {
        switch form {
        case .offset:
            lang.t("`OFFSET` counts from the start: it produces every row before the page and throws them away. **The deeper the page, the more it reads.**",
                   "O `OFFSET` conta desde o começo: produz todas as linhas de antes da página e joga fora. **Quanto mais funda a página, mais ele lê.**")
        case .keyset:
            lang.t("The key of the last row seen is a place in the index. The scan goes down straight to it, and **page 5,001 costs the same as page 1**.",
                   "A chave da última linha vista é um lugar do índice. O scan desce direto até ele, e **a página 5.001 custa o mesmo que a página 1**.")
        case .expandedOr:
            lang.t("It asks the same thing, but the planner doesn't turn the `OR` into a starting point: it enters at the first entry and filters, **as expensive as `OFFSET`**.",
                   "Pergunta a mesma coisa, mas o planner não tira do `OR` um ponto de partida: entra na primeira entrada e filtra, **tão caro quanto o `OFFSET`**.")
        }
    }
}

// MARK: A virada

private struct PageTurnFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var cursor = PageTurn.Cursor.offset

    var body: some View {
        let turn = PageTurn(cursor)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Second page by", "Segunda página por"), selection: $cursor, options: [
                (.offset, "OFFSET 5"), (.keyset, "(created_at, id) <"), (.onlyTime, "created_at <"),
            ])
            FigureSteps(notes: notes(turn), tallest: [2]) { step in
                VStack(spacing: 12) {
                    LiveSQL(step < 2 ? Self.first : query(cursor), reserving: PageTurn.Cursor.allCases.map(query))
                    PageTurnRows(turn: turn, step: step)
                }
            }
            .id(cursor)
        }
    }

    private static let first = "SELECT id, created_at FROM sales\nORDER BY created_at DESC, id DESC LIMIT 5"

    private func query(_ cursor: PageTurn.Cursor) -> String {
        switch cursor {
        case .offset: Self.first + " OFFSET 5"
        case .keyset: "SELECT id, created_at FROM sales\nWHERE (created_at, id) < ('20:53:48', 119996)\nORDER BY created_at DESC, id DESC LIMIT 5"
        case .onlyTime: "SELECT id, created_at FROM sales\nWHERE created_at < '20:53:48'\nORDER BY created_at DESC, id DESC LIMIT 5"
        }
    }

    private func notes(_ turn: PageTurn) -> [String] {
        let ending = switch cursor {
        case .offset:
            lang.t("The new sale pushed everything down one position, and `OFFSET 5` skips five from the new top: **sale 119996 shows up again**.",
                   "A venda nova empurrou tudo uma posição, e o `OFFSET 5` pula cinco a partir do topo novo: **a venda 119996 aparece outra vez**.")
        case .keyset:
            lang.t("“After this row” doesn't depend on what arrived above it. The second page starts **exactly where the first stopped**.",
                   "“Depois desta linha” não depende do que chegou acima dela. A segunda página começa **exatamente onde a primeira parou**.")
        case .onlyTime:
            lang.t("Sales 119995 and 119994 have the same time as the last one seen, and `<` skips the tie: **they don't appear on any page**. The `id` in the key is what breaks the tie.",
                   "As vendas 119995 e 119994 têm a mesma hora da última vista, e o `<` pula o empate: **elas não aparecem em página nenhuma**. É o `id` na chave que desempata.")
        }
        return [
            lang.t("The first page: the five newest sales. The last one is 119996.", "A primeira página: as cinco vendas mais novas. A última é a 119996."),
            lang.t("While the person reads, a sale arrives, and goes to the top of the list.", "Enquanto a pessoa lê, chega uma venda, que vai para o topo da lista."),
            ending,
        ]
    }
}

private struct PageTurnRows: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let turn: PageTurn
    let step: Int

    var body: some View {
        let s = scale.figureScale, sales = (step > 0 ? [PageTurn.arriving] : []) + turn.before
        VStack(spacing: 3) {
            ForEach(sales) { row($0).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .frame(maxWidth: 400 * s)
    }

    private func row(_ sale: PageTurn.Sale) -> some View {
        let s = scale.figureScale, font = Theme.scaled(12, scale: scale, maxFactor: 1.4)
        let first = turn.first.contains(sale.id), second = step == 2 && turn.second.contains(sale.id)
        let twice = first && second, lost = step == 2 && turn.lost.contains(sale.id), new = sale == PageTurn.arriving
        let tint = twice || lost ? AccessInk.wasted : first ? AccessInk.index : second ? AccessInk.kept : new ? AccessInk.now : Theme.secondary
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(spacing: 0) {
            Text(verbatim: "\(sale.id)").fontWeight(.semibold).frame(width: 70 * s, alignment: .leading)
            Text(verbatim: clock(sale.instant)).foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            Text(twice ? lang.t("pages 1 and 2", "páginas 1 e 2") : lost ? lang.t("on no page", "em página nenhuma") : first ? lang.t("page 1", "página 1") : second ? lang.t("page 2", "página 2") : new ? lang.t("just arrived", "acabou de chegar") : "")
                .font(font.weight(.semibold)).foregroundStyle(tint)
        }
        .font(font.monospaced())
        .padding(.horizontal, 10)
        .padding(.vertical, 3.5)
        .background(tint.opacity(first || second || lost || new ? 0.14 : 0), in: shape)
        .overlay(shape.strokeBorder(twice || lost ? tint : tint.opacity(0.25), lineWidth: twice || lost ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func clock(_ instant: Int) -> String {
        let day = instant % 86_400
        return [day / 3600, day / 60 % 60, day % 60].map { ($0 < 10 ? "0" : "") + "\($0)" }.joined(separator: ":")
    }
}
