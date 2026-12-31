import Foundation
import Testing
@testable import SQLCore

/// The other figures of chapter 14: the costs, the composite indexes, the bitmap and BRIN, measured
/// again on the server.
extension DatabaseTests {
    private typealias Rows = (_ sql: String) async throws -> [[String]]

    /// Runs with the indexes created in a transaction that is rolled back.
    private static func with(_ indexes: String..., body: (Rows) async throws -> Void) async throws {
        let c = try grader(fresh: false)
        _ = try await c.exec("DROP INDEX IF EXISTS c14.figure_user, c14.figure_type, c14.figure_composite, c14.figure_brin")
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c14, public")
        for index in indexes { _ = try await c.exec("CREATE INDEX \(index)") }
        _ = try await c.exec("ANALYZE events")
        try await body { sql in try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        _ = try await c.exec("ROLLBACK")
    }

    /// The top node of the plan, measured.
    private static func plan(_ rows: Rows, _ condition: String, analyze: Bool = true) async throws -> [String: Any] {
        let json = try await rows("EXPLAIN (\(analyze ? "ANALYZE, " : "")FORMAT JSON) SELECT * FROM events WHERE \(condition)")[0][0]
        return try #require(((try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])?.first)?["Plan"] as? [String: Any])
    }

    private static func pages(_ node: [String: Any]) -> Int { (node["Shared Hit Blocks"] as? Int ?? 0) + (node["Shared Read Blocks"] as? Int ?? 0) }

    @Test func theAccessCostsAreTheServers() async throws {
        try await Self.with("figure_user ON events (user_id)") { rows in
            // A sample the size of the table: with the usual one, the estimate changes on every run.
            _ = try await rows("SET LOCAL default_statistics_target = 1000")
            _ = try await rows("ANALYZE events")
            for ssd in [false, true] {
                _ = try await rows("SET LOCAL random_page_cost = \(ssd ? "1.1" : "4")")
                for column in AccessCosts.Column.allCases {
                    let costs = AccessCosts(column, ssd: ssd)
                    for point in costs.points where [0.5, 2, 20, 50, 80].contains(point.share) {
                        let condition = "\(column.rawValue) BETWEEN 1 AND \(Int((point.share / 100 * Double(column.distinct)).rounded()))"
                        for path in AccessCosts.Path.allCases {
                            for (setting, one) in [("seqscan", AccessCosts.Path.seqScan), ("indexscan", .indexScan), ("bitmapscan", .bitmap)] {
                                _ = try await rows("SET LOCAL enable_\(setting) = \(path == one ? "on" : "off")")
                            }
                            let node = try await Self.plan(rows, condition, analyze: false)
                            let found = try #require(node["Total Cost"] as? Double), expected = costs.cost(path, share: point.share)
                            #expect(node["Node Type"] as? String == path.rawValue)
                            // The figure was measured with the ordinary sample, which is further
                            // off at small fractions.
                            #expect(abs(found - expected) <= expected * (point.share < 5 ? 0.12 : 0.05), "\(column) \(path) \(point.share)%: \(found), and the figure says \(expected)")
                        }
                    }
                }
            }
        }
    }

    @Test(arguments: CompositeIndex.Query.allCases)
    func theCompositeIndexIsReadLikeThat(_ query: CompositeIndex.Query) async throws {
        for reading in CompositeIndex(query).readings {
            try await Self.with("figure_composite ON events (\(reading.columns.joined(separator: ", ")))") { rows in
                _ = try await rows("SET LOCAL enable_seqscan = off")
                _ = try await rows("SET LOCAL enable_indexscan = off")
                let heap = try await Self.plan(rows, query.condition)
                let index = try #require((heap["Plans"] as? [[String: Any]])?.first)
                #expect(index["Index Name"] as? String == "figure_composite")
                #expect((index["Actual Rows"] as? NSNumber)?.intValue == reading.kept)
                #expect(index["Index Searches"] as? Int == reading.searches)
                // A connection's first read also goes through the metapage.
                #expect(abs(Self.pages(index) - reading.pages) <= 3, "\(reading.columns): \(Self.pages(index)) pages")
            }
        }
    }

    @Test func theBitmapVisitsEachPageOnce() async throws {
        try await Self.with("figure_user ON events (user_id)", "figure_type ON events (type)") { rows in
            _ = try await rows("SET LOCAL enable_seqscan = off")
            let condition = "user_id BETWEEN \(HeapVisits.users.lowerBound) AND \(HeapVisits.users.upperBound)"
            let bitmap = try await Self.plan(rows, condition)
            #expect(bitmap["Exact Heap Blocks"] as? Int == HeapVisits.marked.count { $0 > 0 })
            #expect((bitmap["Actual Rows"] as? NSNumber)?.intValue == HeapVisits.rows)
            #expect(HeapVisits.marked.reduce(0, +) == HeapVisits.rows)

            _ = try await rows("SET LOCAL work_mem = '64kB'")
            let short = try await Self.plan(rows, condition)
            #expect(short["Exact Heap Blocks"] as? Int == HeapVisits.exact)
            #expect(short["Lossy Heap Blocks"] as? Int == HeapVisits.lossy)
            #expect((short["Rows Removed by Index Recheck"] as? NSNumber)?.intValue == HeapVisits.recheck)
            #expect(HeapVisits.vague.count == HeapVisits.lossy)

            _ = try await rows("SET LOCAL work_mem = '4MB'")
            let both = try await Self.plan(rows, "type = 'erro' AND user_id < 2000")
            #expect((both["Plans"] as? [[String: Any]])?.first?["Node Type"] as? String == "BitmapAnd")
            #expect(both["Exact Heap Blocks"] as? Int == HeapVisits.both.count { $0 > 0 })
            #expect((both["Actual Rows"] as? NSNumber)?.intValue == HeapVisits.both.reduce(0, +))
            #expect(HeapVisits.errors.count { $0 > 0 } == 200 && HeapVisits.errors.reduce(0, +) == 1000)
            #expect(HeapVisits.lowUsers.allSatisfy { $0 > 0 } && HeapVisits.lowUsers.reduce(0, +) == 19_990)

            // One visit per row, plus the index pages.
            _ = try await rows("SET LOCAL enable_bitmapscan = off")
            let index = try await Self.plan(rows, condition)
            #expect(index["Node Type"] as? String == "Index Scan")
            #expect((HeapVisits.rows...HeapVisits.rows + 60).contains(Self.pages(index)))
        }
    }

    @Test func theBrinRulesOutTheSameRanges() async throws {
        for (column, asked, condition) in [
            (BrinSummary.Column.created, 59 * 1440..<66 * 1440, "created_at >= '2025-03-01' AND created_at < '2025-03-08'"),
            (.created, 90 * 1440..<97 * 1440, "created_at >= '2025-04-01' AND created_at < '2025-04-08'"),
            (.user, 4001..<4501, "user_id BETWEEN 4001 AND 4500"),
        ] {
            try await Self.with("figure_brin ON events USING brin (\(column.rawValue))") { rows in
                _ = try await rows("SET LOCAL enable_seqscan = off")
                let node = try await Self.plan(rows, condition), reading = BrinSummary(column).reading(asked)
                #expect(node["Lossy Heap Blocks"] as? Int == reading.pages)
                #expect((node["Actual Rows"] as? NSNumber)?.intValue == reading.rows)
                #expect((node["Rows Removed by Index Recheck"] as? NSNumber)?.intValue == reading.discarded)
            }
        }
    }
}
