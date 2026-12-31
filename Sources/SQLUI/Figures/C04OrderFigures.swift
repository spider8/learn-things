import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 4: the logical order of a query.
enum C04OrderFigures: String, FigureGroup {
    case logicalOrder = "logical-order"
    case onVersusWhere = "left-join-on-vs-where"
    case logicalVersusPhysical = "logical-vs-physical"

    var body: some View {
        switch self {
        case .logicalOrder: LogicalOrderFigure()
        case .onVersusWhere: OnVersusWhereFigure()
        case .logicalVersusPhysical: LogicalVersusPhysicalFigure()
        }
    }
}

/// The table each clause hands to the next, and the names that already exist in it.
private struct LogicalOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var filter = OrderSketch.Filter.notCancelled
    @State private var having = OrderSketch.Having.count(2)
    @Namespace private var rows

    var body: some View {
        let sketch = OrderSketch(filter: filter, having: having)
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu("WHERE", selection: $filter, options: [
                    (.notCancelled, "p.status <> 'cancelado'"), (.none, lang.t("no WHERE", "sem WHERE")), (.alias, "orders >= 2"),
                ])
                FigureMenu("HAVING", selection: $having, options: [1, 2, 3].map { (.count($0), "count(*) >= \($0)") } + [(.alias, "orders >= 2")])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureSteps(notes: sketch.stages.map { note(sketch, $0) }, pace: .milliseconds(2200)) { step in
                let stage = sketch.stages[step], failed = stage == sketch.failure
                VStack(spacing: 14) {
                    SideBySide(spacing: 18) {
                        QueryLines(sketch.query().map { ($0.stage.rawValue, $0.text) }, lit: [stage.rawValue], tint: failed ? RowInk.dropped : RowInk.work)
                        // The first table is the tallest: the hidden copy holds its place.
                        ZStack(alignment: .top) {
                            orders(sketch, filtered: false, stand: true).hidden().accessibilityHidden(true)
                            table(sketch, stage)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    names(stage, failed: failed)
                }
            }
            .id("\(filter) \(having)")
        }
    }

    // MARK: The current table

    @ViewBuilder private func table(_ sketch: OrderSketch, _ stage: OrderSketch.Stage) -> some View {
        switch stage {
        case .from: orders(sketch, filtered: false)
        case .filter: orders(sketch, filtered: sketch.failure != .filter)
        case .group: piles(sketch, filtered: false)
        case .having: piles(sketch, filtered: sketch.failure != .having)
        case .select: output(sketch.kept, limit: false)
        case .order: output(sketch.sorted, limit: false)
        case .limit: output(sketch.sorted, limit: true)
        }
    }

    private func orders(_ sketch: OrderSketch, filtered: Bool, stand: Bool = false) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 3) {
            ForEach(OrderSketch.orders) { order in
                let gone = filtered && !sketch.filtered.contains { $0.id == order.id }
                GridRow {
                    chip(order, look: gone ? .gone : .idle).matchedGeometryEffect(id: stand ? -order.id : order.id, in: rows)
                    FigureNote(order.uf, color: Theme.text).fixedSize()
                    FigureNote(order.cancelled ? "cancelado" : "entregue", color: order.cancelled ? RowInk.dropped : Theme.secondary).fixedSize()
                }
                .opacity(gone ? 0.6 : 1)
                .accessibilityElement(children: .combine)
                .accessibilityHidden(gone)
            }
        }
        .fixedSize()
    }

    private func piles(_ sketch: OrderSketch, filtered: Bool) -> some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach([0, 2], id: \.self) { first in
                GridRow {
                    ForEach(sketch.groups[first ..< first + 2]) { group in
                        let gone = filtered && !sketch.kept.contains { $0.uf == group.uf }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                FigureTitle(group.uf, color: gone ? RowInk.dropped : RowInk.work, mono: true)
                                FigureNote("count(*) = \(group.orders.count)", color: gone ? RowInk.dropped : Theme.text).fixedSize()
                            }
                            ForEach(group.orders) { chip($0, look: gone ? .gone : .idle).matchedGeometryEffect(id: $0.id, in: rows) }
                            Spacer(minLength: 0)
                        }
                        .padding(9)
                        .frame(maxWidth: 190 * scale.figureScale, maxHeight: .infinity, alignment: .topLeading)
                        .background((gone ? RowInk.dropped : RowInk.work).opacity(gone ? 0.03 : 0.08), in: box)
                        .overlay(box.strokeBorder((gone ? RowInk.dropped : RowInk.work).opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: gone ? [4, 3] : [])))
                        .accessibilityElement(children: .combine)
                        .accessibilityHidden(gone)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func output(_ groups: [OrderSketch.Group], limit: Bool) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow { ForEach(["state", "orders", "customers"], id: \.self) { FigureTitle($0, color: RowInk.kept, mono: true) } }
            ForEach(Array(groups.enumerated()), id: \.element.id) { place, group in
                let look: RowLook = limit && place >= 2 ? .gone : .idle
                GridRow {
                    ValueBox(text: group.uf, tint: RowInk.key, look: look, width: 58)
                    ValueBox(text: "\(group.orders.count)", tint: RowInk.kept, look: look, width: 78)
                    ValueBox(text: "\(group.customers)", tint: RowInk.kept, look: look, width: 78)
                }
                .accessibilityElement(children: .combine)
                .accessibilityHidden(look == .gone)
            }
        }
        .fixedSize()
        .padding(.top, 6)
    }

    private func chip(_ order: OrderSketch.Order, look: RowLook) -> some View {
        RowChip(text: "\(order.id) \(order.name)", tint: look == .gone ? RowInk.dropped : RowInk.left, look: look)
    }

    private var box: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous) }

    // MARK: The names

    private enum Name: String, CaseIterable {
        case id = "p.id", status = "p.status", customer = "c.name", uf = "c.state", count = "count(*)", orders = "orders", customers = "customers"

        func exists(at stage: OrderSketch.Stage) -> Bool {
            switch self {
            case .id, .status, .customer: stage.rawValue < OrderSketch.Stage.group.rawValue
            case .uf: stage != .limit
            case .count: stage.rawValue >= OrderSketch.Stage.group.rawValue && stage != .limit
            case .orders, .customers: stage == .select || stage == .order
            }
        }
        var tint: Color {
            switch self {
            case .id, .status, .customer: RowInk.left
            case .uf: RowInk.key
            case .count: RowInk.work
            case .orders, .customers: RowInk.kept
            }
        }
    }

    private func names(_ stage: OrderSketch.Stage, failed: Bool) -> some View {
        VStack(spacing: 6) {
            FigureNote(lang.t("Names this step can use", "Nomes que esta etapa pode usar"))
            FlowLayout(spacing: 5) {
                ForEach(Name.allCases, id: \.self) { name in
                    let wanted = failed && name == .orders
                    let born = stage == .select && (name == .orders || name == .customers)
                    RowChip(text: name.rawValue, tint: wanted ? RowInk.dropped : name.tint, look: wanted ? .gone : name.exists(at: stage) ? (born ? .lit : .idle) : .faded)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Names this step can use: ", "Nomes que esta etapa pode usar: ") + Name.allCases.filter { $0.exists(at: stage) }.map(\.rawValue).joined(separator: ", "))
    }

    // MARK: As notas

    private func note(_ sketch: OrderSketch, _ stage: OrderSketch.Stage) -> String {
        if stage == sketch.failure {
            let clause = stage == .filter ? "WHERE" : "HAVING"
            return lang.t("`\(clause)` asks for `orders`, a name that is only born in `SELECT`. Error `42703`: the server refuses the whole query before it reads a single row.",
                          "O `\(clause)` pede `orders`, um nome que só nasce no `SELECT`. Erro `42703`: o servidor recusa a consulta inteira, antes de ler qualquer linha.")
        }
        let dropped = sketch.groups.filter { group in !sketch.kept.contains { $0.uf == group.uf } }.map(\.uf)
        switch stage {
        case .from:
            return lang.t("`FROM` and `JOIN` build the first table: each order with its customer, ten rows.", "`FROM` e `JOIN` montam a primeira tabela: cada pedido com o seu cliente, dez linhas.")
        case .filter:
            return sketch.filter == .none
                ? lang.t("With no `WHERE`, the ten rows go on, the two canceled ones included.", "Sem `WHERE`, as dez linhas seguem, com as duas canceladas.")
                : lang.t("`WHERE` looks at one row at a time and drops 23 and 46, which are canceled. Eight are left.", "O `WHERE` olha uma linha por vez e descarta a 23 e a 46, canceladas. Ficam oito.")
        case .group:
            return lang.t("`GROUP BY` piles the rows up by state. From here on **each pile is one row**: there is no longer a `p.id`, only what is the same in the whole pile or is computed over it.",
                          "O `GROUP BY` empilha as linhas por UF. Daqui em diante **cada monte é uma linha**: não há mais um `p.id`, só o que é igual no monte inteiro ou se calcula sobre ele.")
        case .having:
            let names = dropped.formatted(.list(type: .and).locale(lang.locale))
            return dropped.isEmpty
                ? lang.t("`HAVING` looks at one pile at a time. All four pass.", "O `HAVING` olha um monte por vez. Os quatro passam.")
                : lang.t("`HAVING` looks at one pile at a time and drops \(names).", "O `HAVING` olha um monte por vez e descarta \(names).")
        case .select:
            return lang.t("`SELECT` turns each pile into an output row. **The aliases `orders` and `customers` are born here.**", "O `SELECT` transforma cada monte numa linha de saída. **Os aliases `orders` e `customers` nascem aqui.**")
        case .order:
            return lang.t("`ORDER BY` runs later, so it can use the alias `orders`. Ties go by state.", "O `ORDER BY` roda depois, e por isso pode usar o alias `orders`. O empate sai pela UF.")
        case .limit:
            return lang.t("`LIMIT 2` only counts rows, and no column name is valid in it. ", "O `LIMIT 2` só conta linhas, e nenhum nome de coluna vale nele. ")
                + (sketch.kept.count > 2 ? lang.t("The first two come out.", "Saem as duas primeiras.")
                    : sketch.kept.count == 1 ? lang.t("There is only one row here, and it cuts nothing.", "Aqui só há uma linha, e ele não corta nada.")
                    : lang.t("There are only two rows here, and it cuts nothing.", "Aqui só há duas linhas, e ele não corta nada."))
        }
    }
}

/// The same filter in the `ON` and in the `WHERE` of a `LEFT JOIN`, with the return of the
/// unmatched rows in between.
private struct OnVersusWhereFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var place = OuterFilterSketch.Place.on

    private static let on = ["SELECT c.name, count(p.id)", "FROM customers c", "LEFT JOIN orders p ON p.customer_id = c.id", "     AND p.status = 'cancelado'", "GROUP BY c.id"]
    private static let filter = ["SELECT c.name, count(p.id)", "FROM customers c", "LEFT JOIN orders p ON p.customer_id = c.id", "WHERE p.status = 'cancelado'", "GROUP BY c.id"]

    var body: some View {
        let sketch = OuterFilterSketch(place)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Where the condition goes", "Onde fica a condição"), selection: $place, options: [
                (.on, lang.t("status in ON", "status no ON")), (.filter, lang.t("status in WHERE", "status no WHERE")),
            ])
            FigureSteps(notes: sketch.moments.map { note($0) }, pace: .milliseconds(2400)) { step in
                let moment = sketch.moments[step]
                VStack(spacing: 14) {
                    SideBySide(spacing: 18, alignment: .center) {
                        QueryLines((place == .on ? Self.on : Self.filter).enumerated().map { ($0.offset, $0.element) }, lit: lit(moment))
                        table(sketch, moment)
                    }
                    counts(sketch, shown: moment == .count)
                }
            }
            .id(place)
        }
    }

    private func lit(_ moment: OuterFilterSketch.Moment) -> Set<Int> {
        switch moment {
        case .pairs: [1, 2]
        case .on: place == .on ? [2, 3] : [2]
        case .back: [2]
        case .filter: [3]
        case .count: [0, 4]
        }
    }

    private func table(_ sketch: OuterFilterSketch, _ moment: OuterFilterSketch.Moment) -> some View {
        let late = moment == .filter || moment == .count
        // The two places for the returned rows exist from the start: the table doesn't change height.
        let returned = sketch.returned.map(Optional.some) + Array(repeating: nil, count: 2 - sketch.returned.count)
        return Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 5) {
            GridRow {
                FigureTitle("c.name", color: RowInk.left, mono: true)
                FigureTitle("p.id", color: RowInk.right, mono: true)
                FigureTitle("p.status", color: RowInk.right, mono: true)
            }
            ForEach(OuterFilterSketch.pairs) { row in
                let gone = moment != .pairs && !sketch.matched.contains { $0.id == row.id } || late && !sketch.result.contains { $0.id == row.id }
                line(row, look: gone ? .gone : moment == .on || moment == .filter ? .lit : .idle)
            }
            ForEach(returned.indices, id: \.self) { i in
                let there = returned[i] != nil && moment != .pairs && moment != .on
                let row = returned[i] ?? OuterFilterSketch.alone
                let gone = late && !sketch.result.contains { $0.id == row.id }
                line(row, look: gone ? .gone : moment == .back ? .lit : .idle).opacity(there ? 1 : 0).accessibilityHidden(!there)
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
    }

    private func line(_ row: OuterFilterSketch.Row, look: RowLook) -> some View {
        GridRow {
            ValueBox(text: row.customer, tint: RowInk.left, look: look, width: 84, height: 26, size: 13)
            ValueBox(text: row.order.map { "\($0)" } ?? "NULL", tint: row.order == nil ? nil : RowInk.right, look: look, width: 58, height: 26, size: 13)
            ValueBox(text: row.status ?? "NULL", tint: row.status == nil ? nil : RowInk.right, look: look, width: 92, height: 26, size: 13)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHidden(look == .gone)
    }

    private func counts(_ sketch: OuterFilterSketch, shown: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(OuterFilterSketch.customers, id: \.id) { customer in
                let count = sketch.counts.first { $0.name == customer.name }?.count
                ScoreTile(shown ? count.map { "\($0)" } ?? lang.t("no row", "sem linha") : " ", customer.name, tint: count == nil ? RowInk.dropped : RowInk.kept, lit: shown)
            }
        }
    }

    private func note(_ moment: OuterFilterSketch.Moment) -> String {
        switch moment {
        case .pairs:
            lang.t("Three customers and some of their orders. The key makes four pairs; Wanda never bought anything.", "Três clientes e alguns dos pedidos deles. A chave forma quatro pares; a Wanda nunca comprou.")
        case .on:
            place == .on
                ? lang.t("The `ON` asks for two things, and only 207 passes both. The other pairs do not match.", "O `ON` pede duas coisas, e só o 207 passa nas duas. Os outros pares não casam.")
                : lang.t("The `ON` only asks for the key, and the four pairs match.", "O `ON` só pede a chave, e os quatro pares casam.")
        case .back:
            place == .on
                ? lang.t("Ana and Wanda were left without a pair. The `LEFT JOIN` **gives them back**, with `NULL` on the order side.", "A Ana e a Wanda ficaram sem par. O `LEFT JOIN` as **devolve**, com `NULL` do lado do pedido.")
                : lang.t("Only Wanda was left without a pair, and the `LEFT JOIN` **gives her back** with `NULL`.", "Só a Wanda ficou sem par, e o `LEFT JOIN` a **devolve** com `NULL`.")
        case .filter:
            lang.t("Now the `WHERE` runs. `NULL = 'cancelado'` is not true: Wanda, who had just come back, is thrown out, and so is Ana.", "Agora roda o `WHERE`. `NULL = 'cancelado'` não é verdadeiro: a Wanda, que tinha acabado de voltar, é descartada, e a Ana também.")
        case .count:
            place == .on
                ? lang.t("Three rows, one per customer. `count(p.id)` skips the `NULL` and gives **zero** to Ana and Wanda.", "Três linhas, uma por cliente. O `count(p.id)` pula o `NULL` e dá **zero** para a Ana e a Wanda.")
                : lang.t("Only one row is left, Gabriela's: **the same result as an `INNER JOIN`**.", "Sobra uma linha só, a da Gabriela: **o mesmo resultado de um `INNER JOIN`**.")
        }
    }
}

/// The same result by two paths: what the definition dictates and what the executor does.
private struct LogicalVersusPhysicalFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var statusFirst = true
    @State private var ufFirst = true

    var body: some View {
        let sketch = PushdownSketch(statusFirst: statusFirst, ufFirst: ufFirst)
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                FigureCheck(lang.t("test `p.status = 'cancelado'` before the join", "testar `p.status = 'cancelado'` antes do join"), isOn: $statusFirst)
                FigureCheck(lang.t("test `c.state = 'SP'` before the join", "testar `c.state = 'SP'` antes do join"), isOn: $ufFirst)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            SideBySide(spacing: 14) {
                path(lang.t("The definition", "A definição"), tint: RowInk.work) {
                    HStack(alignment: .top, spacing: 8) { count(PushdownSketch.orders, "orders", RowInk.left); count(PushdownSketch.customers, "customers", RowInk.right) }
                    down
                    count(PushdownSketch.orders * PushdownSketch.customers, lang.t("pairs in the product", "pares no produto"), RowInk.work)
                    down
                    count(PushdownSketch.orders, lang.t("pass the ON", "passam no ON"), RowInk.work)
                    down
                    count(PushdownSketch.result.count, lang.t("pass the WHERE", "passam no WHERE"), RowInk.kept)
                }
                path(lang.t("The execution", "A execução"), tint: RowInk.key) {
                    HStack(alignment: .top, spacing: 8) { count(PushdownSketch.orders, "orders", RowInk.left); count(PushdownSketch.customers, "customers", RowInk.right) }
                    down
                    HStack(alignment: .top, spacing: 8) {
                        count(sketch.left, statusFirst ? "cancelado" : lang.t("all of them", "todos"), RowInk.left)
                        count(sketch.right, ufFirst ? "SP" : lang.t("all of them", "todos"), RowInk.right)
                    }
                    down
                    count(sketch.joined, lang.t("leave the Hash Join", "saem do Hash Join"), RowInk.key)
                    down
                    count(PushdownSketch.result.count, statusFirst && ufFirst ? lang.t("nothing left to test", "nada mais a testar") : lang.t("pass the Filter", "passam no Filter"), RowInk.kept)
                }
            }
            .animation(.smooth(duration: 0.35), value: statusFirst)
            .animation(.smooth(duration: 0.35), value: ufFirst)
            FigureNote(note(sketch), reserving: [(true, true), (true, false), (false, true), (false, false)].map { note(PushdownSketch(statusFirst: $0.0, ufFirst: $0.1)) }, lines: .center)
                .frame(maxWidth: 560)
        }
    }

    private var down: some View {
        Image(systemName: "arrow.down").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.secondary).accessibilityHidden(true)
    }

    private func count(_ n: Int, _ label: String, _ tint: Color) -> some View {
        ScoreTile(lang.number(n), label, tint: tint, minimum: 118)
    }

    private func path(_ title: String, tint: Color, @ViewBuilder steps: () -> some View) -> some View {
        FigureTile {
            VStack(spacing: 7) {
                FigureTitle(title, color: tint)
                steps()
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func note(_ sketch: PushdownSketch) -> String {
        let read = sketch.left + sketch.right
        let work = lang.t("The join receives \(lang.many(read, "row", "rows", "linha", "linhas")) and gives out \(sketch.joined).", "O join recebe \(lang.many(read, "row", "rows", "linha", "linhas")) e devolve \(sketch.joined).")
        let answer = lang.t(" The three orders are always the same: 69, 92 and 115.", " Os três pedidos são sempre os mesmos: 69, 92 e 115.")
        return sketch.statusFirst && sketch.ufFirst
            ? work + lang.t(" This is the plan PostgreSQL picks.", " É o plano que o PostgreSQL escolhe.") + answer
            : work + answer
    }
}
