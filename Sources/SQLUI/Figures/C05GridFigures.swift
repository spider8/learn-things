import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A grade de todos os pares de duas tabelas. O `ON` apaga células; o outer join e o `EXISTS` olham as
/// linhas e as colunas que ficaram vazias.
struct JoinGridFigure: View {
    @Environment(\.appLanguage) private var lang
    let kinds: [JoinGridSketch.Kind]
    @State private var kind: JoinGridSketch.Kind
    @State private var onlyAna = false

    init(kinds: [JoinGridSketch.Kind], start: JoinGridSketch.Kind) {
        self.kinds = kinds
        _kind = State(initialValue: start)
    }

    private enum Moment { case product, on, margin, result }

    var body: some View {
        let sketch = JoinGridSketch(kind, onlyAna: onlyAna)
        let moments = moments(sketch)
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu(lang.t("Join", "Junção"), selection: $kind, options: kinds.map { ($0, $0.rawValue) })
                if kinds.count > 2 {
                    FigureMenu("ON", selection: $onlyAna, options: [(false, "p.customer_id = c.id"), (true, "p.customer_id = c.id AND c.name = 'Ana'")])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LiveSQL(sketch.sql, reserving: kinds.map { JoinGridSketch($0, onlyAna: kinds.count > 2).sql })
            FigureSteps(notes: moments.map { note(sketch, $0) }, pace: .milliseconds(2300)) { step in
                SideBySide(spacing: 18, alignment: .center) {
                    grid(sketch, moments[step])
                    result(sketch, shown: moments[step] == .result).frame(maxWidth: 340)
                }
            }
            .id("\(kind) \(onlyAna)")
        }
    }

    private func moments(_ sketch: JoinGridSketch) -> [Moment] {
        switch sketch.kind {
        case .cross: [.product, .result]
        case .inner: [.product, .on, .result]
        default: [.product, .on, .margin, .result]
        }
    }

    // MARK: A grade

    private func grid(_ sketch: JoinGridSketch, _ moment: Moment) -> some View {
        let filtered = moment != .product, answered = moment == .margin || moment == .result
        return Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(JoinGridSketch.orders, id: \.id) { order in
                    VStack(spacing: 0) {
                        FigureTitle("#\(order.id)", color: RowInk.right, mono: true)
                        FigureNote("\(order.customer)")
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("order \(order.id), customer \(order.customer)", "pedido \(order.id), cliente \(order.customer)"))
                }
                if sketch.kind.keepsLeft || !sketch.kind.isJoin {
                    FigureNote(sketch.kind.isJoin ? lang.t("no pair", "sem par") : lang.t("any cell?", "há célula?")).fixedSize()
                }
            }
            ForEach(JoinGridSketch.customers.indices, id: \.self) { row in
                let customer = JoinGridSketch.customers[row], empty = sketch.rowIsEmpty(row)
                GridRow {
                    HStack(spacing: 5) {
                        FigureTitle(customer.name, color: RowInk.left, mono: true)
                        FigureNote("\(customer.id)")
                    }
                    .fixedSize()
                    .gridColumnAlignment(.leading)
                    .accessibilityElement(children: .combine)
                    ForEach(JoinGridSketch.orders.indices, id: \.self) { cell(on: !filtered || sketch.matches(row, $0)) }
                    if sketch.kind.keepsLeft {
                        ValueBox(text: "NULL", look: .lit, width: 46, height: 34).opacity(answered && empty ? 1 : 0).accessibilityHidden(!(answered && empty))
                    } else if !sketch.kind.isJoin {
                        let yes = !empty, goes = yes == (sketch.kind == .exists)
                        ValueBox(text: yes ? lang.t("yes", "sim") : lang.t("no", "não"), tint: goes ? RowInk.kept : RowInk.dropped, look: goes ? .lit : .idle, width: 46, height: 34)
                            .opacity(answered ? 1 : 0).accessibilityHidden(!answered)
                    }
                }
            }
            if sketch.kind.keepsRight {
                GridRow {
                    FigureNote(lang.t("no pair", "sem par")).fixedSize()
                    ForEach(JoinGridSketch.orders.indices, id: \.self) { column in
                        let empty = answered && sketch.columnIsEmpty(column)
                        ValueBox(text: "NULL", look: .lit, width: 46, height: 34).opacity(empty ? 1 : 0).accessibilityHidden(!empty)
                    }
                }
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
    }

    private func cell(on: Bool) -> some View {
        JoinCell(on: on).accessibilityLabel(on ? lang.t("pair kept", "par aceso") : lang.t("pair turned off", "par apagado"))
    }

    // MARK: O resultado

    private func result(_ sketch: JoinGridSketch, shown: Bool) -> some View {
        let rows = sketch.result
        return ChipBox(title: lang.t("result", "resultado"), detail: shown ? lang.many(rows.count, "row", "rows", "linha", "linhas") : " ", tint: RowInk.kept) {
            ForEach(shown ? rows : [], id: \.self) { chip($0, sketch) }
        } most: {
            ForEach(kinds.contains(.cross) ? JoinGridSketch(.cross).result : JoinGridSketch(.full).result, id: \.self) { chip($0, sketch) }
        }
    }

    private func chip(_ row: JoinGridSketch.Row, _ sketch: JoinGridSketch) -> some View {
        let returned = sketch.kind.isJoin && (row.customer == nil || row.order == nil)
        let text = sketch.kind.isJoin ? "\(row.customer ?? "NULL")  \(row.order.map { "#\($0)" } ?? "NULL")" : row.customer ?? ""
        return RowChip(text: text, tint: returned ? RowInk.null : RowInk.kept, look: returned ? .lit : .idle)
    }

    // MARK: As notas

    private func note(_ sketch: JoinGridSketch, _ moment: Moment) -> String {
        let count = sketch.result.count
        switch moment {
        case .product:
            return sketch.kind == .cross
                ? lang.t("Every customer with every order: 3 × 4 = **12 pairs**. There is no `ON` to turn any of them off.", "Cada cliente com cada pedido: 3 × 4 = **12 pares**. Não há `ON` para apagar nenhum.")
                : lang.t("The starting point is always the same: every customer with every order, 12 pairs.", "O ponto de partida é sempre o mesmo: cada cliente com cada pedido, 12 pares.")
        case .on:
            if sketch.onlyAna {
                return lang.t("The `ON` now also asks for the name. Bruno's pair with #3 goes out too, and **his row is left empty**.", "O `ON` agora pede também o nome. O par do Bruno com o #3 se apaga também, e **a linha dele fica vazia**.")
            }
            return lang.t("The `ON` turns off the pairs that are not TRUE. Three are left. Wanda's row and the column of #4 are empty: nobody has customer 99.",
                          "O `ON` apaga os pares que não dão TRUE. Sobram três. A linha da Wanda e a coluna do #4 ficam vazias: ninguém tem o id 99.")
        case .margin:
            let names = JoinGridSketch.customers.indices.filter(sketch.rowIsEmpty).map { JoinGridSketch.customers[$0].name }.formatted(.list(type: .and).locale(lang.locale))
            let columns = JoinGridSketch.orders.indices.filter(sketch.columnIsEmpty).map { "#\(JoinGridSketch.orders[$0].id)" }.formatted(.list(type: .and).locale(lang.locale))
            switch sketch.kind {
            case .left: return lang.t("`LEFT` gives back the **empty rows**: \(names), with `NULL` in place of the order.", "O `LEFT` devolve as **linhas vazias**: \(names), com `NULL` no lugar do pedido.")
            case .right: return lang.t("`RIGHT` gives back the **empty columns**: \(columns), with `NULL` in place of the customer.", "O `RIGHT` devolve as **colunas vazias**: \(columns), com `NULL` no lugar do cliente.")
            case .full: return lang.t("`FULL` gives back both: the empty rows (\(names)) and the empty columns (\(columns)).", "O `FULL` devolve os dois: as linhas vazias (\(names)) e as colunas vazias (\(columns)).")
            default: return lang.t("`\(sketch.kind.rawValue)` does not take the pairs. For each row it only asks **whether any cell is lit**.", "O `\(sketch.kind.rawValue)` não leva os pares. Para cada linha, ele só pergunta **se há alguma célula acesa**.")
            }
        case .result:
            switch sketch.kind {
            case .cross: return lang.t("Twelve rows. Any join starts from here and only takes rows away.", "Doze linhas. Todo join parte daqui e só tira linhas.")
            case .inner: return sketch.onlyAna
                ? lang.t("Two rows, both Ana's. In an `INNER JOIN` the condition on the customer is a plain filter.", "Duas linhas, as duas da Ana. Num `INNER JOIN`, a condição sobre o cliente é um filtro comum.")
                : lang.t("Three rows. Ana comes out twice because her row has two lit cells: **that is where duplicates come from**.", "Três linhas. A Ana sai duas vezes porque a linha dela tem duas células acesas: **é daí que vêm as duplicatas**.")
            case .left where sketch.onlyAna: return lang.t("Still four rows. The condition did not filter Bruno out: it only kept him from matching, and he came back with `NULL`.", "Continuam quatro linhas. A condição não filtrou o Bruno: só o impediu de casar, e ele voltou com `NULL`.")
            case .exists: return lang.t("\(lang.many(count, "row", "rows", "linha", "linhas")). Ana comes out **once**, although she has two lit cells.", "\(lang.many(count, "row", "rows", "linha", "linhas")). A Ana sai **uma vez**, embora tenha duas células acesas.")
            case .notExists: return lang.t("Only the empty rows come out. It is the `LEFT JOIN` margin without the pairs.", "Saem só as linhas vazias. É a margem do `LEFT JOIN`, sem os pares.")
            default: return lang.t("\(lang.many(count, "row", "rows", "linha", "linhas")): the pairs first, then what came back. The cells did not change.", "\(lang.many(count, "row", "rows", "linha", "linhas")): os pares e, depois, o que voltou. As células não mudaram.")
            }
        }
    }
}

/// Uma célula da grade: um par aceso ou apagado, com o sinal além da cor.
private struct JoinCell: View {
    @Environment(\.textScale) private var scale
    let on: Bool

    var body: some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Image(systemName: on ? "circle.fill" : "minus")
            .font(Theme.scaled(on ? 11 : 10, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(on ? RowInk.kept : Theme.secondary)
            .frame(width: 46 * s, height: 34 * s)
            .background(RowInk.kept.opacity(on ? 0.2 : 0), in: shape)
            .overlay(shape.strokeBorder(on ? RowInk.kept.opacity(0.7) : Theme.hairline, style: StrokeStyle(lineWidth: on ? 1.5 : 1, dash: on ? [] : [3, 3])))
    }
}
