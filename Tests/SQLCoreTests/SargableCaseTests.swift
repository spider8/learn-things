import Foundation
import Testing
@testable import SQLCore

extension DatabaseTests {
    /// Each condition in the figures of chapters 13 and 16, run on the server: the node, the rows,
    /// the pages and the keys shown.
    @Test(arguments: SargableCase.filters + SargableCase.rewrites) func theConditionReadsWhatTheFigureSays(_ item: SargableCase) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = \(item.schema), public")
        let table = item.schema == "c13" ? "access_log" : "sales"
        if let before = item.before { _ = try await c.exec("\(before); ANALYZE \(table)") }
        let plan = try await c.exec("EXPLAIN (ANALYZE, FORMAT JSON) \(item.sql)").rows[0][0] ?? ""
        var node = try #require(((try JSONSerialization.jsonObject(with: Data(plan.utf8)) as? [[String: Any]])?.first)?["Plan"] as? [String: Any])
        if node["Node Type"] as? String == "Aggregate" { node = try #require((node["Plans"] as? [[String: Any]])?.first) }
        #expect(node["Node Type"] as? String == item.node)
        #expect(node["Actual Rows"] as? Double == Double(item.kept))
        #expect((node["Rows Removed by Filter"] as? Int).map { $0 + item.kept } == (item.usesIndex ? nil : item.computed))
        let pages = (node["Shared Hit Blocks"] as? Int ?? 0) + (node["Shared Read Blocks"] as? Int ?? 0)
        // After a VACUUM, the index-only scan skips the table pages. A write undone by another test
        // clears the mark of the page it touched, and the scan goes back to it.
        let fetches = node["Heap Fetches"] as? Int ?? 0
        #expect(item.id == "range" ? (4...item.pages).contains(pages) : (item.pages...item.pages + fetches).contains(pages),
                "\(item.id): \(pages), \(fetches) idas à tabela")

        #expect(try await c.exec("SELECT pg_relation_size('\(table)') / 8192").rows == [["\(item.tablePages)"]])
        if !item.hits.isEmpty {
            let hits = try await c.exec("SELECT DISTINCT (ctid::text::point)[0]::int AS p FROM \(table) WHERE \(item.condition) ORDER BY p").rows
            #expect(hits.map { $0[0] ?? "" } == item.hits.map(String.init))
        }
        let position = try await c.exec("""
            SELECT count(*) FILTER (WHERE k < first), count(*) FILTER (WHERE k <= last)
            FROM (SELECT \(item.indexed) AS k FROM \(table)) t, (SELECT min(\(item.indexed)) AS first, max(\(item.indexed)) AS last FROM \(table) WHERE \(item.condition)) m
            """).rows[0].map { Double($0 ?? "")! / 120_000 }
        #expect(abs(position[0] - item.match.lowerBound) < 1e-9 && abs(position[1] - item.match.upperBound) < 1e-9)

        // The keys shown exist, in order, and only the ones that qualify are marked.
        let shown = item.id == "cast" || item.id == "range" ? "to_char(created_at, 'DD/MM HH24:MI')" : "(\(item.indexed))::text"
        for key in item.keys {
            let row = try await c.exec("SELECT bool_and(\(item.condition)) FROM \(table) WHERE \(shown) = '\(key.key)'").rows[0][0]
            #expect(row == (key.matches ? "t" : "f"), "\(key.key)")
        }
        _ = try await c.exec("ROLLBACK")
    }
}
