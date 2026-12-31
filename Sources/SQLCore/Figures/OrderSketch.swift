/// The query of section 4.1 after each stage of the logical order, over ten orders of the store.
package struct OrderSketch: Sendable {
    package struct Order: Identifiable, Sendable {
        package let id: Int
        package let name: String
        package let uf: String
        package let cancelled: Bool
    }

    package struct Group: Identifiable, Sendable {
        package let uf: String
        package let orders: [Order]
        package var id: String { uf }
        /// The name is enough: among these ten orders there are no two identical customers.
        package var customers: Int { Set(orders.map(\.name)).count }
    }

    package enum Stage: Int, CaseIterable, Sendable { case from, filter, group, having, select, order, limit }
    package enum Filter: CaseIterable, Sendable { case notCancelled, none, alias }
    package enum Having: Hashable, Sendable { case count(Int), alias }

    package let filter: Filter
    package let having: Having

    package init(filter: Filter = .notCancelled, having: Having = .count(2)) {
        self.filter = filter
        self.having = having
    }

    package static let orders = [
        (4, "Bruno", "RJ", false), (5, "Lucas", "RJ", false), (6, "Sofia", "SP", false), (7, "Bernardo", "PR", false), (8, "Felipe", "RS", false),
        (10, "Xavier", "SP", false), (22, "Elisa", "PR", false), (23, "Lucas", "RJ", true), (24, "Sofia", "SP", false), (46, "Bernardo", "PR", true),
    ].map { Order(id: $0.0, name: $0.1, uf: $0.2, cancelled: $0.3) }

    /// The stage in which a name doesn't exist yet: the query is rejected there.
    package var failure: Stage? { filter == .alias ? .filter : having == .alias ? .having : nil }
    package var stages: [Stage] { Stage.allCases.filter { $0.rawValue <= (failure ?? .limit).rawValue } }

    package var filtered: [Order] { filter == .notCancelled ? Self.orders.filter { !$0.cancelled } : Self.orders }
    package var groups: [Group] {
        ["SP", "RJ", "PR", "RS"].map { uf in Group(uf: uf, orders: filtered.filter { $0.uf == uf }) }
    }
    package var kept: [Group] {
        guard case .count(let least) = having else { return groups }
        return groups.filter { $0.orders.count >= least }
    }
    package var sorted: [Group] { kept.sorted { ($1.orders.count, $0.uf) < ($0.orders.count, $1.uf) } }
    package var limited: [Group] { Array(sorted.prefix(2)) }

    /// The lines of the query, each with the stage it belongs to.
    package func query(from table: String = "orders") -> [(stage: Stage, text: String)] {
        var lines: [(stage: Stage, text: String)] = [
            (.select, "SELECT c.state, count(*) AS orders,"), (.select, "       count(DISTINCT c.id) AS customers"),
            (.from, "FROM \(table) p"), (.from, "JOIN customers c ON c.id = p.customer_id"),
        ]
        switch filter {
        case .notCancelled: lines.append((.filter, "WHERE p.status <> 'cancelado'"))
        case .none: break
        case .alias: lines.append((.filter, "WHERE orders >= 2"))
        }
        lines.append((.group, "GROUP BY c.state"))
        switch having {
        case .count(let least): lines.append((.having, "HAVING count(*) >= \(least)"))
        case .alias: lines.append((.having, "HAVING orders >= 2"))
        }
        return lines + [(.order, "ORDER BY orders DESC, c.state"), (.limit, "LIMIT 2")]
    }
}

/// A filter on the right table of a `LEFT JOIN`, in `ON` or in `WHERE`.
package struct OuterFilterSketch: Sendable {
    package enum Place: CaseIterable, Sendable { case on, filter }
    package enum Moment: Sendable { case pairs, on, back, filter, count }

    package struct Row: Identifiable, Sendable {
        package let customer: String
        /// No order: the row the `LEFT JOIN` returns with `NULL`.
        package let order: Int?
        package let status: String?
        package var id: String { "\(customer) \(order ?? 0)" }
        package var cancelled: Truth { status.map { $0 == "cancelado" ? .yes : .no } ?? .unknown }
    }

    package static let customers = [(id: 1, name: "Ana"), (id: 7, name: "Gabriela"), (id: 23, name: "Wanda")]
    package static let pairs = [
        Row(customer: "Ana", order: 18, status: "enviado"), Row(customer: "Ana", order: 57, status: "entregue"),
        Row(customer: "Gabriela", order: 15, status: "entregue"), Row(customer: "Gabriela", order: 207, status: "cancelado"),
    ]

    /// The customer with no orders at all: the row that comes back with `NULL` in both versions.
    package static let alone = Row(customer: "Wanda", order: nil, status: nil)

    package let place: Place

    package init(_ place: Place) { self.place = place }

    package var moments: [Moment] { place == .on ? [.pairs, .on, .back, .count] : [.pairs, .on, .back, .filter, .count] }
    package var matched: [Row] { place == .on ? Self.pairs.filter { $0.cancelled == .yes } : Self.pairs }
    package var returned: [Row] {
        Self.customers.filter { customer in !matched.contains { $0.customer == customer.name } }.map { Row(customer: $0.name, order: nil, status: nil) }
    }
    package var result: [Row] {
        let rows = matched + returned
        return place == .on ? rows : rows.filter { $0.cancelled == .yes }
    }
    /// `count(p.id)` per customer. Whoever is not in the result has no row, not even with zero.
    package var counts: [(name: String, count: Int)] {
        Self.customers.compactMap { customer in
            let rows = result.filter { $0.customer == customer.name }
            return rows.isEmpty ? nil : (customer.name, rows.count { $0.order != nil })
        }
    }
}

/// Two filters and a join: how many rows pass at each point, with each filter before or after the join.
package struct PushdownSketch: Sendable {
    package let statusFirst: Bool
    package let ufFirst: Bool

    package init(statusFirst: Bool, ufFirst: Bool) {
        self.statusFirst = statusFirst
        self.ufFirst = ufFirst
    }

    package static let orders = 240, customers = 30, cancelled = 10, fromSP = 9
    /// The orders of customers from SP.
    package static let ordersFromSP = 70
    package static let result = [(id: 69, name: "João Pereira"), (id: 92, name: "Yasmin Correia"), (id: 115, name: "Karina Ribeiro")]

    package var left: Int { statusFirst ? Self.cancelled : Self.orders }
    package var right: Int { ufFirst ? Self.fromSP : Self.customers }
    package var joined: Int {
        switch (statusFirst, ufFirst) {
        case (true, true): Self.result.count
        case (true, false): Self.cancelled
        case (false, true): Self.ordersFromSP
        case (false, false): Self.orders
        }
    }
}
