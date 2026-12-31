import Foundation

/// The same small table of five products, compared with an average computed in three ways: once per
/// outer row, only once, or once per group and then looked up.
package struct CorrelatedSketch: Sendable {
    package enum Mode: CaseIterable, Sendable { case correlated, once, grouped }

    package struct Row: Sendable, Equatable {
        package let id: Int, name: String, category: Int, price: Double
    }

    package struct Moment: Sendable {
        /// The outer row under examination, and how many have been decided.
        package var outer: Int?
        package var judged = 0
        /// The inner one runs at this step, for this category (nil: for the whole table).
        package var running = false
        package var category: Int?
        /// The value the row is compared against.
        package var average: Double?
        package var runs = 0
        package var read = 0
    }

    package static let rows = [
        Row(id: 1, name: "Notebook Pro 14", category: 3, price: 8999),
        Row(id: 2, name: "Notebook Air 13", category: 3, price: 5499),
        Row(id: 3, name: "Notebook Gamer X", category: 3, price: 10999),
        Row(id: 21, name: "Estante de livros", category: 9, price: 689),
        Row(id: 22, name: "Sofá 3 lugares", category: 9, price: 3299),
    ]

    package let mode: Mode
    package init(_ mode: Mode) { self.mode = mode }

    package static func average(_ category: Int?) -> Double {
        let prices = rows.filter { category == nil || $0.category == category }.map(\.price)
        return prices.reduce(0, +) / Double(prices.count)
    }

    package func passes(_ row: Row) -> Bool { row.price > Self.average(mode == .once ? nil : row.category) }

    package var moments: [Moment] {
        let rows = Self.rows
        var now = Moment(), all = [now]
        if mode != .correlated {
            now.running = true
            now.average = mode == .once ? Self.average(nil) : nil
            now.runs = 1
            now.read = rows.count
            all.append(now)
            now.running = false
        }
        for (i, row) in rows.enumerated() {
            now.outer = i
            now.judged = i + 1
            now.category = mode == .once ? nil : row.category
            now.average = Self.average(now.category)
            if mode == .correlated {
                now.running = true
                now.runs += 1
                now.read += rows.count
            }
            all.append(now)
        }
        now.outer = nil
        now.running = false
        now.category = nil
        all.append(now)
        return all
    }

    package var sql: String {
        switch mode {
        case .correlated: "SELECT p.id FROM products p WHERE p.price > (SELECT avg(q.price) FROM products q WHERE q.category_id = p.category_id)"
        case .once: "SELECT p.id FROM products p WHERE p.price > (SELECT avg(q.price) FROM products q)"
        case .grouped: "SELECT p.id FROM products p JOIN (SELECT category_id, avg(price) AS average FROM products GROUP BY category_id) m ON m.category_id = p.category_id WHERE p.price > m.average"
        }
    }
}

/// A CTE over the chapter's 50 thousand events: when it becomes a separate stage, and how much is
/// read in each case.
package struct FenceSketch: Sendable {
    package enum Keyword: String, CaseIterable, Sendable { case none = "", materialized = "MATERIALIZED", not = "NOT MATERIALIZED" }
    package enum Reason: Sendable { case asked, volatile, twice, once, refused }

    package let twice: Bool, keyword: Keyword, volatile: Bool

    package init(twice: Bool, keyword: Keyword, volatile: Bool) {
        self.twice = twice
        self.keyword = keyword
        self.volatile = volatile
    }

    package static let table = 50_000
    /// The rows of users 42 and 7.
    package static let matches = [60, 20]

    package var reason: Reason {
        if keyword == .materialized { return .asked }
        if volatile { return .volatile }
        if keyword == .not { return .refused }
        return twice ? .twice : .once
    }

    /// The CTE is computed entirely before anyone filters.
    package var fenced: Bool { reason == .asked || reason == .volatile || reason == .twice }

    package var pages: Int { fenced ? 368 : twice ? 67 : 45 }
    package var stored: Int? { fenced ? volatile ? 3580 : 3246 : nil }
    package var kept: [Int] { twice ? Self.matches : [Self.matches[0]] }

    package var cte: String { "WITH e AS \(keyword == .none ? "" : keyword.rawValue + " ")(SELECT *\(volatile ? ", random() AS r" : "") FROM events)" }
    package var main: String {
        twice
            ? "SELECT a.id, b.id FROM e a JOIN e b ON b.created_at::date = a.created_at::date WHERE a.user_id = 42 AND b.user_id = 7"
            : "SELECT * FROM e WHERE user_id = 42"
    }
}
