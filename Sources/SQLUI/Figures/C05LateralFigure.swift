import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The lateral subquery redone for each customer, with their id written in place of `c.id`.
struct LateralFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var keepsEmpty = false

    var body: some View {
        let sketch = LateralSketch(keepsEmpty: keepsEmpty)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Join", "Junção"), selection: $keepsEmpty, options: [(false, "CROSS JOIN LATERAL"), (true, "LEFT JOIN LATERAL … ON true")])
            FigureSteps(notes: (0..<6).map { note(sketch, $0) }, pace: .milliseconds(2400)) { step in
                let turn = step / 2, sent = step % 2 == 1
                VStack(spacing: 14) {
                    SideBySide(spacing: 18, alignment: .center) {
                        QueryLines(sketch.sql(id: "\(LateralSketch.customers[turn].id)").enumerated().map { ($0.offset, $0.element) }, lit: sent ? [2, 8] : [5, 6, 7], tint: RowInk.right)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 6) {
                                ForEach(LateralSketch.customers.indices, id: \.self) { i in
                                    RowChip(text: "\(LateralSketch.customers[i].id) \(LateralSketch.customers[i].name)", tint: RowInk.left, look: i == turn ? .lit : i < turn ? .faded : .idle)
                                }
                            }
                            inside(turn, sent: sent)
                        }
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                    }
                    result(sketch, rows: (0...turn).flatMap { $0 < turn || sent ? sketch.rows($0) : [] })
                }
            }
            .id(keepsEmpty)
        }
    }

    /// The orders the subquery finds for the current customer, already sorted; `LIMIT` cuts off the rest.
    private func inside(_ turn: Int, sent: Bool) -> some View {
        let orders = LateralSketch.customers[turn].orders
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                FigureTitle("p.id", color: RowInk.right, mono: true).frame(width: 62, alignment: .leading)
                FigureTitle("day", color: RowInk.right, mono: true)
            }
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 5) { ForEach(LateralSketch.customers[0].orders) { line($0, look: .idle) } }.hidden().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(orders.enumerated()), id: \.element.id) { i, order in line(order, look: i >= 2 ? .gone : sent ? .idle : .lit) }
                }
                if orders.isEmpty { FigureNote(lang.t("no rows", "nenhuma linha"), color: RowInk.dropped).fixedSize() }
            }
        }
    }

    private func line(_ order: LateralSketch.Order, look: RowLook) -> some View {
        HStack(spacing: 5) {
            ValueBox(text: "\(order.id)", tint: RowInk.right, look: look, width: 56, height: 26, size: 13)
            ValueBox(text: order.day, tint: RowInk.right, look: look, width: 104, height: 26, size: 13)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHidden(look == .gone)
    }

    private func result(_ sketch: LateralSketch, rows: [LateralSketch.Row]) -> some View {
        ChipBox(title: lang.t("result", "resultado"), detail: lang.many(rows.count, "row so far", "rows so far", "linha até aqui", "linhas até aqui"), tint: RowInk.kept) {
            ForEach(rows) { chip($0) }
        } most: { ForEach(LateralSketch(keepsEmpty: true).result) { chip($0) } }
    }

    private func chip(_ row: LateralSketch.Row) -> some View {
        RowChip(text: "\(row.customer)  \(row.order.map { "\($0.id)" } ?? "NULL")", tint: row.order == nil ? RowInk.null : RowInk.kept, look: row.order == nil ? .lit : .idle)
    }

    private func note(_ sketch: LateralSketch, _ step: Int) -> String {
        let customer = LateralSketch.customers[step / 2]
        switch step {
        case 0: return lang.t("Vitor's row comes in. The subquery runs with **22 in place of `c.id`**, sorts his orders and `LIMIT 2` cuts the rest.", "Entra a linha do Vitor. A subconsulta roda com **22 no lugar de `c.id`**, ordena os pedidos dele, e o `LIMIT 2` corta o resto.")
        case 2: return lang.t("Next row: the same subquery **runs again**, now with 23. Wanda never bought anything, and it returns nothing.", "Próxima linha: a mesma subconsulta **roda de novo**, agora com 23. A Wanda nunca comprou, e ela não devolve nada.")
        case 3: return sketch.keepsEmpty
            ? lang.t("`LEFT` keeps the outer row even so: Wanda goes to the result with `NULL`. The `ON true` accepts whatever the subquery returns.", "O `LEFT` preserva a linha de fora mesmo assim: a Wanda vai para o resultado com `NULL`. O `ON true` aceita o que a subconsulta devolver.")
            : lang.t("Nothing to pair with: `CROSS JOIN` **loses Wanda**, like an inner join.", "Não há com o que juntar: o `CROSS JOIN` **perde a Wanda**, como um inner join.")
        case 4: return lang.t("And once more, with 24. That is one run per outer row: an index on `orders(customer_id, created_at)` makes each one cheap.", "E mais uma vez, com 24. É uma execução por linha de fora: um índice em `orders(customer_id, created_at)` deixa cada uma barata.")
        default: return lang.t("\(customer.name)'s two rows go to the result, next to the name.", "As duas linhas de \(customer.name) vão para o resultado, ao lado do nome.")
        }
    }
}
