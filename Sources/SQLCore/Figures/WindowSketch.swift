import Foundation

/// The days of January with a sale: each one minus its row number gives the island key.
package enum IslandSketch {
    package struct Day: Sendable, Equatable, Identifiable {
        package let day: Int, number: Int
        package var id: Int { day }
        /// The January day the subtraction lands on.
        package var key: Int { day - number }
    }

    package static let days = [4, 5, 7, 10, 12, 13, 17, 18, 19, 22, 23, 24, 25, 28, 29, 30, 31].enumerated().map { Day(day: $1, number: $0 + 1) }

    package static var islands: [(key: Int, days: [Day])] {
        Dictionary(grouping: days, by: \.key).sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}

/// Customer 2's orders: the flag goes up when the gap exceeds the limit, and the sum numbers the session.
package struct SessionSketch: Sendable {
    package struct Order: Sendable { package let date: String, gap: Int? }

    package static let orders = [
        Order(date: "2025-01-22", gap: nil), Order(date: "2025-02-04", gap: 13), Order(date: "2025-02-17", gap: 13),
        Order(date: "2025-04-07", gap: 49), Order(date: "2025-04-20", gap: 13), Order(date: "2025-05-03", gap: 13),
        Order(date: "2025-05-16", gap: 13), Order(date: "2025-05-29", gap: 13), Order(date: "2025-07-17", gap: 49),
    ]

    package let limit: Int
    package init(limit: Int) { self.limit = limit }

    package var flags: [Int] { Self.orders.map { $0.gap.map { $0 > limit ? 1 : 0 } ?? 1 } }
    package var sessions: [Int] { flags.reduce(into: []) { $0.append(($0.last ?? 0) + $1) } }
    /// Days since the first order.
    package static var offsets: [Int] { orders.reduce(into: []) { $0.append(($0.last ?? 0) + ($1.gap ?? 0)) } }
}

/// The chapter's scoreboard, with a two-way tie and a three-way tie.
package enum RankSketch {
    package enum Kind: String, CaseIterable, Sendable { case row = "row_number", rank, dense = "dense_rank" }

    package static let board: [(name: String, points: Int)] = [
        ("Ana", 95), ("Bia", 90), ("Caio", 90), ("Duda", 85), ("Edu", 80), ("Fábio", 80), ("Gil", 80), ("Hugo", 70),
    ]

    package static func value(_ kind: Kind, _ index: Int) -> Int {
        let points = board[index].points
        return switch kind {
        case .row: index + 1
        case .rank: board.filter { $0.points > points }.count + 1
        case .dense: Set(board.map(\.points).filter { $0 > points }).count + 1
        }
    }

    package static func passing(_ kind: Kind, _ cut: Int) -> Int { board.indices.filter { value(kind, $0) <= cut }.count }
}

/// Six products and the category average: in place of the rows, next to them, or running.
package struct OverSketch: Sendable {
    package enum Mode: CaseIterable, Sendable { case group, partition, ordered }
    package struct Row: Sendable { package let id: Int, name: String, category: Int, cents: Int }

    package static let rows = [
        Row(id: 3, name: "Notebook Gamer X", category: 3, cents: 1_099_900), Row(id: 1, name: "Notebook Pro 14", category: 3, cents: 899_900),
        Row(id: 2, name: "Notebook Air 13", category: 3, cents: 549_900), Row(id: 9, name: "Smartphone S10", category: 5, cents: 399_900),
        Row(id: 10, name: "Smartphone A5", category: 5, cents: 149_900), Row(id: 11, name: "Capa protetora", category: 5, cents: 5_990),
    ]

    package let mode: Mode
    package init(_ mode: Mode) { self.mode = mode }

    /// The rows that go into the average shown on this one: the whole category, or up to it.
    package func frame(_ index: Int) -> [Int] {
        Self.rows.indices.filter { Self.rows[$0].category == Self.rows[index].category && (mode != .ordered || $0 <= index) }
    }

    /// In cents, rounded like `round(…, 2)`.
    package func average(_ index: Int) -> Int {
        let cents = frame(index).map { Self.rows[$0].cents }
        return Int((Double(cents.reduce(0, +)) / Double(cents.count)).rounded())
    }

    package var sql: String {
        switch mode {
        case .group: "SELECT category_id, round(avg(price), 2) AS average\nFROM products\nWHERE category_id IN (3, 5)\nGROUP BY category_id"
        case .partition: "SELECT name, price, round(avg(price)\n  OVER (PARTITION BY category_id), 2) AS average\nFROM products\nWHERE category_id IN (3, 5)"
        case .ordered: "SELECT name, price, round(avg(price)\n  OVER (PARTITION BY category_id ORDER BY price DESC), 2) AS average\nFROM products\nWHERE category_id IN (3, 5)"
        }
    }
}
