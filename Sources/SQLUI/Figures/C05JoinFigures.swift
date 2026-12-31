import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 5: joins in depth.
enum C05JoinFigures: String, FigureGroup {
    case product = "join-product"
    case grid = "join-grid"
    case fanOut = "join-fan-out"
    case lateral = "lateral-per-row"
    case algorithms = "join-algorithms"

    var body: some View {
        switch self {
        case .product: JoinGridFigure(kinds: [.cross, .inner], start: .cross)
        case .grid: JoinGridFigure(kinds: [.inner, .left, .right, .full, .exists, .notExists], start: .left)
        case .lateral: LateralFigure()
        case .algorithms: JoinAlgorithmsFigure()
        case .fanOut: FanOutFigure(parents: FanOutSketch.ana, twin: FanOutSketch.twin)
        }
    }
}

/// One parent with two children in the same query. The parent's card and the value's split into
/// copies, one per row of the first child; the sum and the average sit below, next to the right
/// ones.
struct FanOutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let parents: [FanOutSketch.Parent]
    /// Another parent with a value that already exists: what `sum(DISTINCT)` loses.
    let twin: FanOutSketch.Parent
    /// The tables: the child with several per parent, the parent, the child with the value.
    var tables = (many: "order_items", parent: "orders", value: "payments")
    @State private var way = FanOutSketch.Way.joinAll
    @State private var repeated = false

    var body: some View {
        let sketch = FanOutSketch(parents: parents + (repeated ? [twin] : []))
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Query", "Consulta"), selection: $way, options: [
                (.joinAll, lang.t("join everything", "juntar tudo")), (.aggregateFirst, lang.t("aggregate first", "agregar antes")), (.distinct, "sum(DISTINCT)"),
            ])
            FigureCheck(lang.t("one more order paid with the same amount as order \(twinned)", "mais um pedido pago com o mesmo valor do \(twinned)"), isOn: $repeated.animation(.smooth))
            FigureSteps(notes: (0..<4).map { note(sketch, $0) }, pace: .milliseconds(2600)) { step in
                VStack(spacing: 14) {
                    SideBySide(minimum: 660, alignment: .center) {
                        QueryLines(query, lit: [step])
                        FanOutStage(sketch: sketch, way: way, step: step, tables: tables)
                    }
                    bars(sketch, step)
                }
            }
            .id(way)
        }
    }

    private var twinned: Int { parents.first { $0.value == twin.value }?.id ?? 0 }

    private var query: [(part: Int?, text: String)] {
        let distinct = way == .distinct ? "DISTINCT " : ""
        let select: [(Int?, String)] = [(3, "SELECT sum(\(distinct)pg.value),"), (3, "       avg(\(distinct)pg.value)")]
        let filter: (Int?, String) = (0, "WHERE p.id IN (\((parents.map(\.id) + (repeated ? [twin.id] : [])).map(String.init).joined(separator: ", ")))")
        if way == .aggregateFirst {
            return [(nil, "WITH i AS ("), (1, "  SELECT order_id, count(*)"), (1, "  FROM \(tables.many)"), (1, "  GROUP BY order_id"), (nil, ")")] + select
                + [(0, "FROM \(tables.parent) p"), (2, "JOIN i ON i.order_id = p.id"), (2, "JOIN \(tables.value) pg"), (2, "  ON pg.order_id = p.id"), filter]
        }
        return select + [(0, "FROM \(tables.parent) p"), (1, "JOIN \(tables.many) i"), (1, "  ON i.order_id = p.id"), (2, "JOIN \(tables.value) pg"), (2, "  ON pg.order_id = p.id"), filter]
    }

    private func bars(_ sketch: FanOutSketch, _ step: Int) -> some View {
        let sums = [sketch.sum(.aggregateFirst), sketch.sum(way)], averages = [sketch.average(.aggregateFirst), sketch.average(way)]
        let most = Double(sketch.sum(.joinAll)), top = max(sketch.average(.joinAll), sketch.average(.aggregateFirst))
        func tint(_ right: Bool) -> Color { right ? RowInk.kept : RowInk.dropped }
        return FigureBars(bars: [
            .init(id: "sum", name: lang.t("right sum", "soma certa"), value: lang.cents(Double(sums[0])), part: Double(sums[0]) / most, tint: RowInk.kept),
            .init(id: "mine", name: lang.t("this query's sum", "soma da consulta"), value: lang.cents(Double(sums[1])), part: Double(sums[1]) / most, tint: tint(sums[0] == sums[1]), shown: step == 3),
            .init(id: "avg", name: lang.t("right average", "média certa"), value: lang.cents(averages[0]), part: averages[0] / top, tint: RowInk.kept),
            .init(id: "myavg", name: lang.t("this query's average", "média da consulta"), value: lang.cents(averages[1]), part: averages[1] / top, tint: tint(averages[0] == averages[1]), shown: step == 3),
        ])
    }

    private func note(_ sketch: FanOutSketch, _ step: Int) -> String {
        let first = sketch.parents[0], rows = sketch.values(.joinAll).count
        switch (step, way) {
        case (0, _):
            return lang.t("Each order has several items and one payment. The two children don't know about each other.",
                          "Cada pedido tem vários itens e um pagamento. Os dois filhos não sabem um do outro.")
        case (1, .aggregateFirst):
            return lang.t("Each child shrinks to **one row per order** before meeting the other. The payments already are one per order; if they weren't, they would shrink too.",
                          "Cada filho encolhe para **uma linha por pedido** antes de encontrar o outro. Os pagamentos já são um por pedido; se não fossem, encolheriam também.")
        case (2, .aggregateFirst):
            return lang.t("The joins are now one to one: \(sketch.parents.count) orders in, \(sketch.parents.count) rows out.", "Agora os joins são de um para um: entram \(sketch.parents.count) pedidos, saem \(sketch.parents.count) linhas.")
        case (3, .aggregateFirst):
            return lang.t("Each payment entered the sum once. The sum and the average are right.", "Cada pagamento entrou na soma uma vez. A soma e a média estão certas.")
        case (1, _):
            return lang.t("The join with the items makes one row per item: the \(sketch.parents.count) orders become **\(rows) rows**, and order \(first.id) is in \(first.many.count) of them.",
                          "O join com os itens faz uma linha por item: os \(sketch.parents.count) pedidos viram **\(rows) linhas**, e o pedido \(first.id) está em \(first.many.count) delas.")
        case (2, _):
            return lang.t("The join with the payments stamps the amount on every row of the order. \(lang.cents(Double(first.value))) comes out **\(first.many.count) times**.",
                          "O join com os pagamentos carimba o valor em cada linha do pedido. \(lang.cents(Double(first.value))) sai **\(first.many.count) vezes**.")
        case (_, .distinct):
            return sketch.sum(.distinct) == sketch.sum(.aggregateFirst)
                ? lang.t("`DISTINCT` drops the repeated amounts, and here it happens to be right. Turn on the extra order above.", "O `DISTINCT` descarta os valores repetidos, e aqui acerta por sorte. Ligue o pedido a mais, lá em cima.")
                : lang.t("Two payments have the same amount, and `DISTINCT` keeps only one of them: **\(lang.cents(Double(twin.value)))** is missing from the sum.",
                         "Dois pagamentos têm o mesmo valor, e o `DISTINCT` só fica com um deles: faltam **\(lang.cents(Double(twin.value)))** na soma.")
        default:
            return lang.t("The sum counts each payment once per item. The average leans toward the orders with more items, because they weigh more.",
                          "A soma conta cada pagamento uma vez por item. A média pende para os pedidos com mais itens, que pesam mais.")
        }
    }
}

/// The three columns: the items, the order and the payment, one block of rows per order.
private struct FanOutStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: FanOutSketch
    let way: FanOutSketch.Way
    let step: Int
    let tables: (many: String, parent: String, value: String)

    private struct Block { let parent: FanOutSketch.Parent, top: CGFloat, index: Int }
    private static let row: CGFloat = 29
    private static let gap: CGFloat = 12
    private static let head: CGFloat = 26

    var body: some View {
        let s = scale.figureScale
        let blocks = blocks(s)
        let height = (blocks.last.map { $0.top + CGFloat($0.parent.many.count) * Self.row * s } ?? 0)
        GeometryReader { box in
            let xs = [0.2, 0.55, 0.85].map { box.size.width * $0 }
            ZStack(alignment: .topLeading) {
                ForEach(0..<3, id: \.self) { i in
                    FigureTitle([tables.many, tables.parent, tables.value][i], color: [RowInk.right, RowInk.left, RowInk.key][i], mono: true)
                        .fixedSize()
                        .position(x: xs[i], y: 9 * s)
                }
                ForEach(blocks, id: \.parent.id) { block in
                    ForEach(block.parent.many.indices, id: \.self) { k in
                        copy(block, k, xs: xs, s: s)
                    }
                }
            }
        }
        .frame(height: height)
        .frame(maxWidth: 460 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.parents.map { p in
            lang.t("Order \(p.id): \(p.many.joined(separator: ", ")); paid \(lang.cents(Double(p.value)))", "Pedido \(p.id): \(p.many.joined(separator: ", ")); pago \(lang.cents(Double(p.value)))")
        }.joined(separator: ". "))
    }

    private func blocks(_ s: CGFloat) -> [Block] {
        var top = Self.head * s
        return sketch.parents.enumerated().map { i, parent in
            defer { top += (CGFloat(parent.many.count) * Self.row + Self.gap) * s }
            return Block(parent: parent, top: top, index: i)
        }
    }

    /// Row `k` of the block: the item, and the copies of the order and the value the join put beside it.
    @ViewBuilder private func copy(_ block: Block, _ k: Int, xs: [CGFloat], s: CGFloat) -> some View {
        let n = block.parent.many.count
        let own = block.top + (CGFloat(k) + 0.5) * Self.row * s, middle = block.top + CGFloat(n) / 2 * Self.row * s
        let shrunk = way == .aggregateFirst && step >= 1
        let split = way != .aggregateFirst
        let parentY = split && step >= 1 ? own : middle, valueY = split && step >= 2 ? own : middle
        let itemY = shrunk ? middle : own
        // The value DISTINCT discards: repeated within the order, or equal to that of an earlier order.
        let dropped = way == .distinct && step == 3 && (k > 0 || sketch.parents.prefix(block.index).contains { $0.value == block.parent.value })
        let copied = split && step >= 2 && k > 0
        link(from: xs[0], fromY: itemY, to: xs[1], toY: parentY, shown: !shrunk || k == 0, strong: step >= (split ? 1 : 2))
        link(from: xs[1], fromY: parentY, to: xs[2], toY: valueY, shown: k == 0 || (split && step >= 1), strong: step >= 2)
        RowChip(text: shrunk ? lang.many(n, "item", "items", "item", "itens") : block.parent.many[k], tint: RowInk.right, look: shrunk ? .lit : .idle)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
            .opacity(shrunk && k > 0 ? 0 : 1)
            .position(x: xs[0], y: itemY)
        RowChip(text: "\(block.parent.id)", tint: RowInk.left, look: split && step == 1 && k > 0 ? .lit : .idle)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
            .opacity(k == 0 || (split && step >= 1) ? 1 : 0)
            .position(x: xs[1], y: parentY)
        RowChip(text: lang.cents(Double(block.parent.value)), tint: copied ? RowInk.dropped : RowInk.key, look: dropped ? .gone : copied ? .lit : .idle)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
            .opacity(k == 0 || (split && step >= 2) ? 1 : 0)
            .position(x: xs[2], y: valueY)
    }

    private func link(from x: CGFloat, fromY: CGFloat, to end: CGFloat, toY: CGFloat, shown: Bool, strong: Bool) -> some View {
        Segment(from: CGPoint(x: x, y: fromY), to: CGPoint(x: end, y: toY))
            .stroke(Theme.tertiary.opacity(strong ? 0.9 : 0.4), style: StrokeStyle(lineWidth: strong ? 1.6 : 1, dash: strong ? [] : [4, 3]))
            .opacity(shown ? 1 : 0)
    }
}
