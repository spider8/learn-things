import Foundation
import Testing
@testable import SQLCore

/// The numbers in the figures of chapter 14, against the course server.
extension DatabaseTests {
    @Test func eventosPagesAreTheServers() async throws {
        let c = try Self.grader(fresh: false)
        let table = EventsTable.shared
        let found = try await c.exec("SELECT min(id) FROM c14.events GROUP BY (ctid::text::point)[0]::int ORDER BY (ctid::text::point)[0]::int").rows
        #expect(found.map { $0[0] ?? "" } == table.firsts.map(String.init))
        let rows = try await c.exec("SELECT id, type, user_id, extract(epoch FROM created_at - timestamptz '2025-01-01')::int / 60 FROM c14.events WHERE id % 997 = 0").rows
        for row in rows {
            let id = Int(row[0]!)!
            #expect(row[1...].map { $0 } == [EventsTable.kind(id).rawValue, "\(EventsTable.user(id))", "\(EventsTable.minutes(id))"])
        }
    }

    @Test func theBTreeIsTheServers() async throws {
        let c = try Self.grader(fresh: false)
        func rows(_ sql: String) async throws -> [[String]] { try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        #expect(try await rows("SELECT root, level FROM bt_metap('c14.events_pkey')") == [["\(BTreeWalk.root)", "2"]])
        // Each child of the internal pages: the page and the separator, in machine bytes. The first
        // one of each has no key.
        for inner in 0..<2 {
            let children = try await rows("""
                SELECT (ctid::text::point)[0]::int, data FROM bt_page_items('c14.events_pkey', \(BTreeWalk.inners[inner]))
                OFFSET \(inner == 0 ? 1 : 0)
                """)
            let leaves = inner == 0 ? 0..<BTreeWalk.firstInnerLeaves : BTreeWalk.firstInnerLeaves..<BTreeWalk.leaves
            #expect(children.count == leaves.count)
            for (child, leaf) in zip(children, leaves) {
                #expect(child[0] == "\(BTreeWalk.block(leaf))")
                let key = child[1].split(separator: " ").prefix(4).reversed().reduce(0) { $0 * 256 + Int($1, radix: 16)! }
                #expect(key == (leaf == leaves.lowerBound ? 0 : BTreeWalk.firstKey(leaf)))
            }
        }
    }

    @Test(arguments: [BTreeWalk.Query.one(5), .one(150_000), .one(500_000), .one(0), .one(-5000), .range(1000, 1100), .list([5, 6, 900, 70000])])
    func theBTreeWalkReadsWhatTheServerReads(_ query: BTreeWalk.Query) async throws {
        let c = try Self.grader(fresh: false)
        let plan = try await c.exec("EXPLAIN (ANALYZE, FORMAT JSON) SELECT * FROM c14.events WHERE \(query.condition)").rows[0][0] ?? ""
        let node = try #require(((try JSONSerialization.jsonObject(with: Data(plan.utf8)) as? [[String: Any]])?.first)?["Plan"] as? [String: Any])
        let last = try #require(BTreeWalk(query).steps.last)
        #expect((node["Shared Hit Blocks"] as? Int ?? 0) + (node["Shared Read Blocks"] as? Int ?? 0) == last.pages)
        #expect(node["Index Searches"] as? Int == last.descents)
    }
}
