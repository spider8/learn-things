/// The paths to the 30,000 rows of `user_id BETWEEN 1 AND 3000`, page by page, and the `BitmapAnd`
/// of chapter 14. Which pages have what comes from `EventsTable`; `AccessFigureTests` checks the
/// totals in the server.
public enum HeapVisits {
    public static let users = 1...3000
    /// Rows requested, and how many table pages each path asks the cache for.
    public static let rows = 30_000
    public static let exact = 1003, lossy = 522, recheck = 58_218

    /// How many requested rows each page has.
    public static let marked: [Int] = count { users.contains(EventsTable.user($0)) }
    public static let errors: [Int] = count { EventsTable.kind($0) == .erro }
    public static let lowUsers: [Int] = count { EventsTable.user($0) < 2000 }
    public static let both: [Int] = count { EventsTable.kind($0) == .erro && EventsTable.user($0) < 2000 }

    private static func count(_ fits: (Int) -> Bool) -> [Int] {
        let table = EventsTable.shared
        var pages = [Int](repeating: 0, count: table.pageCount)
        for id in 1...EventsTable.rows where fits(id) { pages[table.page(id)] += 1 }
        return pages
    }

    /// The pages of each row of a user, in the order the index returns them.
    public static func pages(ofUser user: Int) -> [Int] {
        (1...EventsTable.rows).filter { EventsTable.user($0) == user }.map(EventsTable.shared.page)
    }

    /// The pages that lost the position of the rows. The server chooses by the bitmap's internal
    /// order, which it doesn't show: here they are spread out evenly, in the measured quantity.
    public static let vague: Set<Int> = Set((0..<lossy).map { $0 * EventsTable.shared.pageCount / lossy })
}

/// The summaries of a BRIN on `events`: the smallest and largest value of every 128 pages.
public struct BrinSummary: Sendable {
    public enum Column: String, CaseIterable, Sendable { case created = "created_at", user = "user_id" }

    public struct Block: Sendable {
        public let pages: Range<Int>
        public let low, high: Int
        /// The rows of the range.
        public let ids: ClosedRange<Int>
    }

    public static let pagesPerRange = 128
    public let column: Column
    public let blocks: [Block]

    public init(_ column: Column) {
        self.column = column
        let table = EventsTable.shared
        blocks = stride(from: 0, to: table.pageCount, by: Self.pagesPerRange).map { first in
            let pages = first..<min(first + Self.pagesPerRange, table.pageCount)
            let ids = table.firsts[first]...table.rows(in: pages.upperBound - 1).upperBound
            let values = ids.map { Self.value(column, $0) }
            return Block(pages: pages, low: values.min()!, high: values.max()!, ids: ids)
        }
    }

    /// Minutes since January 1, or the user's number.
    public static func value(_ column: Column, _ id: Int) -> Int { column == .created ? EventsTable.minutes(id) : EventsTable.user(id) }

    public struct Reading: Equatable, Sendable { public let blocks: [Int], pages: Int, rows: Int, discarded: Int }

    /// What a range query reads: every range that touches the interval, whole.
    public func reading(_ asked: Range<Int>) -> Reading {
        let hit = blocks.indices.filter { blocks[$0].low < asked.upperBound && blocks[$0].high >= asked.lowerBound }
        let read = hit.reduce(0) { $0 + blocks[$1].ids.count }
        let rows = hit.reduce(0) { $0 + blocks[$1].ids.count { asked.contains(Self.value(column, $0)) } }
        return Reading(blocks: hit, pages: hit.reduce(0) { $0 + blocks[$1].pages.count }, rows: rows, discarded: read - rows)
    }
}
