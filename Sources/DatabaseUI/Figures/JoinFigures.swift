import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum JoinFigures: String, FigureGroup {
    case threeJoins = "three-joins"

    var body: some View {
        switch self {
        case .threeJoins: ThreeJoinsFigure()
        }
    }
}

/// The same join by one of the three paths, one outer row per step, with the pages the step reads.
/// It counts every visit to a leaf, as if there were no cache.
nonisolated struct JoinWalk: Sendable {
    enum Way: String, CaseIterable, Sendable { case loop, index, hash }
    enum Page: Hashable, Sendable { case customers(Int), index, orders(Int) }
    struct Order: Hashable, Sendable { let id: Int, customer: Int }
    struct Step: Sendable {
        /// This step's customer, from 1 to 4; nil at the start and in the hash `open()`.
        var customer: Int?
        var reads: [Page] = []
        var found: [Order] = []
    }

    static let customers = [["Ana", "Bruno"], ["Carla", "Davi"]]
    static let orders = [
        [Order(id: 10, customer: 2), Order(id: 11, customer: 1)],
        [Order(id: 12, customer: 2), Order(id: 13, customer: 4)],
        [Order(id: 14, customer: 1), Order(id: 15, customer: 3)],
    ]

    let way: Way
    let outside: Int
    let steps: [Step]

    /// - outside: how many customers come from outside, starting from the first.
    init(_ way: Way, outside: Int) {
        self.way = way
        self.outside = outside
        let everyOrder = Self.orders.indices.map { Page.orders($0 + 1) }
        var steps = [Step()]
        if way == .hash { steps.append(Step(reads: everyOrder)) }
        for customer in 1...outside {
            // Two customers per page: the outer one is read only on the first of the two.
            var reads = customer.isMultiple(of: 2) ? [] : [Page.customers((customer + 1) / 2)]
            let found = Self.orders.joined().filter { $0.customer == customer }
            switch way {
            case .loop: reads += everyOrder
            case .index: reads += [.index] + found.map { order in .orders(Self.orders.firstIndex { $0.contains(order) }! + 1) }
            case .hash: break
            }
            steps.append(Step(customer: customer, reads: reads, found: found))
        }
        self.steps = steps
    }

    var total: Int { steps.map(\.reads.count).reduce(0, +) }
    func read(through step: Int) -> [Page] { steps.prefix(step + 1).flatMap(\.reads) }
    static func name(_ customer: Int) -> String { customers[(customer - 1) / 2][(customer - 1) % 2] }
}

private struct ThreeJoinsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var way = JoinWalk.Way.loop
    @State private var outside = 4

    private static let outer = TokenPalette.identifier
    private static let inner = TokenPalette.type
    private static let index = PagePalette.color(.indexLeaf)
    private static let memory = TokenPalette.keyword

    var body: some View {
        let walk = JoinWalk(way, outside: outside)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Join", "Junção"), selection: $way, options: JoinWalk.Way.allCases.map { ($0, name($0)) })
                FigurePicker(label: lang.t("Rows outside", "Linhas de fora"), selection: $outside,
                             options: [(4, lang.t("all four customers", "os quatro clientes")), (1, lang.t("only Ana", "só a Ana"))])
            }
            FigureSteps(notes: walk.steps.indices.map { note(walk, $0) }) { step in
                VStack(spacing: 14) {
                    tables(walk, step)
                    rows(walk, step)
                    totals(walk, step)
                }
            }
            .id("\(way) \(outside)")
        }
    }

    // MARK: The pages

    private func tables(_ walk: JoinWalk, _ step: Int) -> some View {
        let read = walk.read(through: step)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 6) {
                FigureTitle(lang.t("customers · outside", "clientes · fora"), color: Self.outer).multilineTextAlignment(.center)
                ForEach(JoinWalk.customers.indices, id: \.self) { page in
                    card(.customers(page + 1), tint: Self.outer, walk, step, read) {
                        ForEach(0..<2, id: \.self) { i in
                            let customer = page * 2 + i + 1
                            line(["\(customer)", JoinWalk.name(customer)], arrow: false, lit: walk.steps[step].customer == customer, tint: Self.outer)
                                .opacity(customer <= walk.outside ? 1 : 0.35)
                        }
                    }
                }
            }
            .frame(maxWidth: 170 * scale.figureScale)
            if walk.way != .loop {
                VStack(spacing: 6) {
                    FigureTitle(walk.way == .index ? lang.t("index", "índice") : lang.t("memory", "memória"),
                                color: walk.way == .index ? Self.index : Self.memory)
                    if walk.way == .index { indexPage(walk, step, read) } else { hashTable(walk, step) }
                }
                .frame(maxWidth: 170 * scale.figureScale)
            }
            VStack(spacing: 6) {
                FigureTitle(lang.t("orders · inside", "pedidos · dentro"), color: Self.inner).multilineTextAlignment(.center)
                ForEach(JoinWalk.orders.indices, id: \.self) { page in
                    card(.orders(page + 1), tint: Self.inner, walk, step, read) {
                        ForEach(JoinWalk.orders[page], id: \.id) { order in
                            line(["\(order.id)", "\(order.customer)"], lit: walk.steps[step].found.contains(order) && walk.way != .hash, tint: Self.inner)
                        }
                    }
                }
            }
            .frame(maxWidth: 170 * scale.figureScale)
        }
    }

    private func card(_ page: JoinWalk.Page, tint: Color, _ walk: JoinWalk, _ step: Int, _ read: [JoinWalk.Page], @ViewBuilder rows: () -> some View) -> some View {
        let times = read.count { $0 == page }
        let title = switch page {
        case .customers(let n), .orders(let n): lang.t("page \(n)", "página \(n)")
        case .index: lang.t("page 1", "página 1")
        }
        return PageCard(title, badge: times > 0 ? "×\(times)" : " ", tint: tint, look: walk.steps[step].reads.contains(page) ? .lit : .idle) {
            VStack(alignment: .leading, spacing: 2) { rows() }
        }
        .accessibilityLabel(title)
        .accessibilityValue(lang.t("read ", "lida ") + lang.many(times, "time", "times", "vez", "vezes"))
    }

    /// A line of the page: the key and, after the arrow, where it points.
    private func line(_ parts: [String], arrow: Bool = true, lit: Bool, tint: Color) -> some View {
        HStack(spacing: 5) {
            Text(parts[0])
            if arrow {
                Image(systemName: "arrow.right").font(Theme.scaled(9, scale: scale, maxFactor: 1.4)).foregroundStyle(lit ? tint : Theme.tertiary).accessibilityHidden(true)
            }
            Text(parts[1])
        }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: lit ? .bold : .regular, design: .monospaced))
            .foregroundStyle(lit ? tint : Theme.text)
            .lineLimit(1)
    }

    /// The index on `customer`: a single leaf, with the entries in customer order.
    private func indexPage(_ walk: JoinWalk, _ step: Int, _ read: [JoinWalk.Page]) -> some View {
        card(.index, tint: Self.index, walk, step, read) {
            ForEach(1...4, id: \.self) { customer in
                line(["\(customer)", ids(customer)], lit: walk.steps[step].customer == customer, tint: Self.index)
            }
        }
    }

    /// The hash table is created in `open()`; before that, its place stays reserved.
    private func hashTable(_ walk: JoinWalk, _ step: Int) -> some View {
        PageCard(lang.t("hash table", "tabela de hash"), tint: Self.memory, look: step == 0 ? .pending : step == 1 ? .lit : .idle) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(1...4, id: \.self) { customer in
                    line(["\(customer)", ids(customer)], lit: walk.steps[step].customer == customer, tint: Self.memory)
                }
            }
            .opacity(step == 0 ? 0 : 1)
        }
    }

    private func ids(_ customer: Int) -> String {
        JoinWalk.orders.joined().filter { $0.customer == customer }.map { "\($0.id)" }.joined(separator: ", ")
    }

    // MARK: What came out and how much it cost

    private func rows(_ walk: JoinWalk, _ step: Int) -> some View {
        FlowLayout(spacing: 6) {
            FigureNote(lang.t("rows out:", "linhas que saíram:")).padding(.vertical, 4)
            ForEach(walk.steps.indices, id: \.self) { i in
                ForEach(walk.steps[i].found, id: \.id) { order in
                    FigureTag(text: "\(JoinWalk.name(order.customer)) \(order.id)", tint: i == step ? accent : nil)
                        .opacity(i <= step ? 1 : 0)
                        .accessibilityHidden(i > step)
                }
            }
        }
    }

    /// The three totals side by side: the one for the chosen path grows with the steps.
    private func totals(_ walk: JoinWalk, _ step: Int) -> some View {
        let most = JoinWalk(.loop, outside: 4).total
        return VStack(alignment: .leading, spacing: 5) {
            FigureNote(lang.t("pages read", "páginas lidas"))
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
                ForEach(JoinWalk.Way.allCases, id: \.self) { other in
                    let current = other == way
                    let total = JoinWalk(other, outside: outside).total
                    let value = current ? walk.read(through: step).count : total
                    GridRow {
                        Text(name(other))
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: current ? .semibold : .regular))
                            .foregroundStyle(current ? Theme.text : Theme.secondary)
                            .fixedSize()
                        GeometryReader { box in
                            Capsule().fill(current ? accent : Theme.tertiary.opacity(0.45))
                                .frame(width: box.size.width * CGFloat(value) / CGFloat(most))
                        }
                        .frame(height: 9 * scale.figureScale)
                        Text("\(value)")
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: current ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(current ? accent : Theme.secondary)
                            .contentTransition(.numericText())
                            .frame(minWidth: 22 * scale.figureScale, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: 420 * scale.figureScale)
    }

    // MARK: The texts

    private func name(_ way: JoinWalk.Way) -> String {
        switch way {
        case .loop: lang.t("nested loop", "laço aninhado")
        case .index: lang.t("index", "índice")
        case .hash: "hash"
        }
    }

    /// The sum doesn't break in the middle of the line.
    private func total(_ sum: String) -> String { " Total: " + sum.replacing(" ", with: "\u{A0}") + "." }

    private func note(_ walk: JoinWalk, _ i: Int) -> String {
        let step = walk.steps[i]
        guard let customer = step.customer else {
            if i == 1 {
                return lang.t("`open()` reads the three pages of orders once and keeps the 6 rows in memory, grouped by customer.",
                              "O `open()` lê as três páginas de pedidos uma vez e guarda as 6 linhas na memória, agrupadas por cliente.")
            }
            return lang.t("Four customers in two pages, six orders in three. Each order points to its customer: order 10 is from customer 2.",
                          "Quatro clientes em duas páginas, seis pedidos em três. Cada pedido aponta para o seu cliente: o 10 é do cliente 2.")
        }
        let who = "**\(JoinWalk.name(customer))**"
        let outer = customer.isMultiple(of: 2) ? nil : lang.t("page \((customer + 1) / 2) of customers", "a página \((customer + 1) / 2) de clientes")
        let last = i == walk.steps.count - 1
        var text: String
        switch walk.way {
        case .loop:
            text = outer.map { lang.t("\(who): \($0), and then every page of orders, to look for a match.", "\(who): \($0), e depois todas as de pedidos, à procura de quem bate.") }
                ?? lang.t("\(who) was already on the page read. The three pages of orders are read again.", "\(who) já estava na página lida. As três de pedidos são lidas de novo.")
            if last { text += total(walk.outside == 4 ? "2 + 4 × 3 = **14**" : "1 + 3 = **4**") }
        case .index:
            let found = step.found.count
            let jump = found == 1 ? lang.t("the index gives 1 order, and it costs a page", "o índice dá 1 pedido, que custa uma página")
                : lang.t("the index gives \(found) orders, and each one costs a page", "o índice dá \(found) pedidos, e cada um custa uma página")
            text = outer.map { lang.t("\(who): \($0); \(jump).", "\(who): \($0); \(jump).") } ?? "\(who): \(jump)."
            if last { text += total(walk.outside == 4 ? "2 + 4 + 6 = **12**" : "1 + 1 + 2 = **4**") }
        case .hash:
            text = outer.map { lang.t("\(who): \($0). The orders come from memory.", "\(who): \($0). Os pedidos vêm da memória.") }
                ?? lang.t("\(who): no page at all. The customer and the orders are already in memory.", "\(who): nenhuma página. O cliente e os pedidos já estão na memória.")
            if last { text += total(walk.outside == 4 ? "3 + 2 = **5**" : "3 + 1 = **4**") }
        }
        if last, walk.outside == 1 {
            text += lang.t(" With one customer the three tie; with 179 pages of orders, only the index escapes reading them all.",
                           " Com um cliente os três empatam; com 179 páginas de pedidos, só o índice escapa de ler todas.")
        }
        return text
    }
}
