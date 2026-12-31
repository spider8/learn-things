/// `sales` from chapter 16, row by row, using the same calculations as the data load.
public enum SalesTable {
    public static let rows = 120_000, users = 20_000, pages = 1023

    public static func cents(_ id: Int) -> Int { 1000 + (id * 7907) % 50_000 }

    public static func status(_ id: Int) -> String { id % 23 == 0 ? "cancelada" : id > 117_000 ? "pendente" : "entregue" }

    public static func partner(_ id: Int) -> Bool { id % 100 != 0 && id % 50 == 1 }

    /// Seconds since the start of 2025. Three sales share each instant.
    public static func instant(_ id: Int) -> Int { id / 3 * 786 }
}

/// A deep page of the list, with the index `(created_at, id)`: how many 8 KB pages each form reads.
/// Measured in the server; `OptimizationFigureTests` measures again.
public struct DeepPage: Sendable {
    public enum Form: CaseIterable, Sendable { case offset, keyset, expandedOr }

    public static let size = 20
    /// How many rows come before the requested page.
    public let depth: Int
    private let fromStart, seek: Int

    public static let all = [(0, 4, 4), (1000, 16, 4), (5000, 69, 4), (10_000, 135, 4), (25_000, 333, 5), (50_000, 657, 4), (75_000, 978, 4), (100_000, 1298, 4)]
        .map { DeepPage(depth: $0.0, fromStart: $0.1, seek: $0.2) }

    public func pages(_ form: Form) -> Int { form == .keyset ? seek : fromStart }
    /// The rows the scan goes through.
    public func rows(_ form: Form) -> Int { form == .keyset ? Self.size : depth + Self.size }
    public var number: Int { depth / Self.size + 1 }
}

/// The turn from the first to the second page, from newest to oldest, five at a time, with a sale
/// that arrives between the two reads.
public struct PageTurn: Sendable {
    public enum Cursor: CaseIterable, Sendable { case offset, keyset, onlyTime }

    public struct Sale: Identifiable, Equatable, Sendable {
        public let id, instant: Int
    }

    public static let size = 5
    /// The new sale arrives ten minutes after the last one.
    public static let arriving = Sale(id: SalesTable.rows + 1, instant: SalesTable.instant(SalesTable.rows) + 600)

    public let before: [Sale]
    public let first, second: [Int]

    public init(_ cursor: Cursor) {
        before = (0..<12).map { Sale(id: SalesTable.rows - $0, instant: SalesTable.instant(SalesTable.rows - $0)) }
        let last = before[Self.size - 1], after = [Self.arriving] + before
        first = before.prefix(Self.size).map(\.id)
        second = switch cursor {
        case .offset: after.dropFirst(Self.size).prefix(Self.size).map(\.id)
        case .keyset: after.filter { ($0.instant, $0.id) < (last.instant, last.id) }.prefix(Self.size).map(\.id)
        case .onlyTime: after.filter { $0.instant < last.instant }.prefix(Self.size).map(\.id)
        }
    }

    public var repeated: [Int] { second.filter(first.contains) }
    /// The sales that ended up between the two pages without appearing in either.
    public var lost: [Int] { before.map(\.id).filter { !first.contains($0) && !second.contains($0) && $0 > second.last! } }
}

/// An `ORDER BY … LIMIT` with a filter: at which positions in the index order the rows that pass are.
public struct FilteredTopN: Sendable {
    public enum Case: CaseIterable, Sendable { case rare, atTheEnd, rightIndex }

    /// The positions, starting at 1, in the order the index is read.
    public let positions: [Int]
    public let entries: Int

    public init(_ example: Case) {
        let ids = 1...SalesTable.rows
        let rare = { SalesTable.partner($0) && SalesTable.status($0) == "cancelada" }
        switch example {
        case .rare:
            // Backwards: from the largest total to the smallest, and on ties from the last row of
            // the file to the first.
            let order = ids.sorted { (SalesTable.cents($0), $0) > (SalesTable.cents($1), $1) }
            positions = order.indices.filter { rare(order[$0]) }.map { $0 + 1 }
            entries = SalesTable.rows
        case .atTheEnd:
            positions = ids.filter { SalesTable.status($0) == "pendente" }
            entries = SalesTable.rows
        case .rightIndex:
            entries = ids.count(where: rare)
            positions = Array(1...entries)
        }
    }

    public func walked(limit: Int) -> Int { positions[limit - 1] }
    /// How many entries it would take, with the rows spread evenly: the planner's calculation.
    public func expected(limit: Int) -> Int { Int((Double(limit) * Double(entries) / Double(positions.count)).rounded()) }
}

/// Deleting users without sales: the `DELETE` and the foreign key trigger, in milliseconds (medians
/// of seven rounds).
public struct ParentDelete: Sendable {
    public let rows: Int
    public let own: Double
    private let scanning, seeking: Double

    public static let all = [(1, 0.01, 2.5, 0.03), (10, 0.01, 27, 0.04), (100, 0.04, 248, 0.34), (1000, 0.3, 2477, 3.4), (5000, 1.4, 12_909, 17.3)]
        .map { ParentDelete(rows: $0.0, own: $0.1, scanning: $0.2, seeking: $0.3) }

    public func trigger(indexed: Bool) -> Double { indexed ? seeking : scanning }
    /// The pages of `sales`, or of its index, read in each check.
    public static func pagesPerCheck(indexed: Bool) -> Int { indexed ? 2 : SalesTable.pages }
}

/// The sales of N users, in three ways: the round trips and the time inside the database, in milliseconds.
public struct RoundTrips: Sendable {
    public enum Way: CaseIterable, Sendable { case loop, batch, join }

    public let users: Int
    private let work: [Way: Double]

    public static let all = [(10, 0.08, 0.05, 0.08), (500, 4.7, 1.4, 5.2), (2000, 13, 3.5, 7.7)]
        .map { RoundTrips(users: $0.0, work: [.loop: $0.1, .batch: $0.2, .join: $0.3]) }

    /// The list of users is one trip. In the loop, each of them is one more; in the batch, all of
    /// them are the second.
    public func trips(_ way: Way) -> Int { way == .loop ? users + 1 : way == .batch ? 2 : 1 }
    public func database(_ way: Way) -> Double { work[way]! }
    public func network(_ way: Way, trip: Double) -> Double { Double(trips(way)) * trip }
    public func total(_ way: Way, trip: Double) -> Double { database(way) + network(way, trip: trip) }
}

/// The report of the partner's canceled ones, before and after the index, with the four numbers
/// read in a plan.
public struct ReportPlan: Sendable {
    public struct Line: Identifiable, Sendable {
        public let id: Int
        public let depth: Int
        public let text: String
        /// What this line answers.
        public let answers: Set<Question>
    }

    public enum Question: Int, CaseIterable, Sendable { case time, waste, buffers, estimate }

    public let lines: [Line]
    public let milliseconds: Double
    public let discarded, pages, estimated, found: Int

    private init(_ lines: [(Int, String, Set<Question>)], ms: Double, discarded: Int, pages: Int) {
        self.lines = lines.enumerated().map { Line(id: $0, depth: $1.0, text: $1.1, answers: $1.2) }
        (milliseconds, self.discarded, self.pages, estimated, found) = (ms, discarded, pages, 105, 104)
    }

    public static let before = ReportPlan([
        (0, "Seq Scan on sales", [.time]),
        (1, "cost=0.00..2823.00 rows=105", [.estimate]),
        (1, "actual time=0.036..5.286 rows=104.00 loops=1", [.time, .estimate]),
        (1, "Rows Removed by Filter: 119896", [.waste]),
        (1, "Buffers: shared hit=1023", [.buffers]),
    ], ms: 5.3, discarded: 119_896, pages: 1023)

    public static let after = ReportPlan([
        (0, "Bitmap Heap Scan on sales", [.time]),
        (1, "cost=5.37..313.15 rows=105", [.estimate]),
        (1, "actual time=0.033..0.139 rows=104.00 loops=1", [.time, .estimate]),
        (1, "Heap Blocks: exact=104", [.waste]),
        (1, "Buffers: shared hit=106", [.buffers]),
    ], ms: 0.16, discarded: 0, pages: 106)
}
