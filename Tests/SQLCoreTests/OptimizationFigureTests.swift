import Foundation
import Testing
@testable import SQLCore

/// The figures of chapter 16, measured again on the server. Times don't count: only the rows, the
/// pages and the round trips.
extension DatabaseTests {
    private typealias Rows = (_ sql: String) async throws -> [[String]]

    private static func chapter16(_ body: (Rows) async throws -> Void) async throws {
        let c = try grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c16, public; SET LOCAL TimeZone = 'America/Sao_Paulo'")
        try await body { sql in try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        _ = try await c.exec("ROLLBACK")
    }

    private static func explain(_ rows: Rows, _ sql: String) async throws -> [String: Any] {
        // The second time the visibility map and the catalog are already in memory.
        _ = try await rows(sql)
        let json = try await rows("EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) \(sql)")[0][0]
        return try #require((try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])?.first)
    }

    private static func pages(_ node: [String: Any]) -> Int { (node["Shared Hit Blocks"] as? Int ?? 0) + (node["Shared Read Blocks"] as? Int ?? 0) }

    @Test func theSalesOfTheFiguresAreTheTables() async throws {
        try await Self.chapter16 { rows in
            let stored = try await rows("SELECT id, (total * 100)::int, status, coalesce(channel, '') = 'parceiro', extract(epoch FROM created_at - timestamptz '2025-01-01 00:00-03')::int FROM sales WHERE id % 37 = 0 OR id > 119000 ORDER BY id")
            for row in stored {
                let id = Int(row[0])!
                #expect(row == [row[0], "\(SalesTable.cents(id))", SalesTable.status(id), SalesTable.partner(id) ? "t" : "f", "\(SalesTable.instant(id))"])
            }
            #expect(try await rows("SELECT count(*), pg_relation_size('sales') / 8192 FROM sales") == [["\(SalesTable.rows)", "\(SalesTable.pages)"]])
        }
    }

    @Test func theDeepPagesCostWhatTheFigureSays() async throws {
        try await Self.chapter16 { rows in
            _ = try await rows("DROP INDEX sales_created_at_idx")
            _ = try await rows("CREATE INDEX figura_page ON sales (created_at, id)")
            for page in DeepPage.all {
                // Before the first page there is no last row seen: any key smaller than all of them works.
                let key = page.depth == 0 ? ["2024-12-31 00:00-03", "0"] : try await rows("SELECT created_at, id FROM sales ORDER BY created_at, id OFFSET \(page.depth - 1) LIMIT 1")[0]
                let order = "ORDER BY created_at, id"
                for (form, sql) in [
                    (DeepPage.Form.offset, "SELECT * FROM sales \(order) OFFSET \(page.depth) LIMIT 20"),
                    (.keyset, "SELECT * FROM sales WHERE (created_at, id) > ('\(key[0])', \(key[1])) \(order) LIMIT 20"),
                    (.expandedOr, "SELECT * FROM sales WHERE created_at > '\(key[0])' OR (created_at = '\(key[0])' AND id > \(key[1])) \(order) LIMIT 20"),
                ] {
                    let plan = try #require(try await Self.explain(rows, sql)["Plan"] as? [String: Any]), scan = try #require((plan["Plans"] as? [[String: Any]])?.first)
                    let found = Self.pages(plan), expected = page.pages(form)
                    #expect(abs(found - expected) <= max(2, expected / 50), "\(form) at \(page.depth): \(found) pages, and the figure says \(expected)")
                    #expect((scan["Actual Rows"] as? Double ?? 0) + Double(scan["Rows Removed by Filter"] as? Int ?? 0) == Double(page.rows(form)))
                }
            }
        }
    }

    @Test(arguments: PageTurn.Cursor.allCases) func theSecondPageIsTheServers(_ cursor: PageTurn.Cursor) async throws {
        let turn = PageTurn(cursor), order = "ORDER BY created_at DESC, id DESC LIMIT 5"
        try await Self.chapter16 { rows in
            let first = try await rows("SELECT id, created_at FROM sales \(order)")
            #expect(first.map(\.[0]) == turn.first.map(String.init))
            let last = first[4]
            _ = try await rows("INSERT INTO sales (id, user_id, created_at, status, total) VALUES (\(PageTurn.arriving.id), 1, '2025-12-30 21:30-03', 'pendente', 1)")
            let second = switch cursor {
            case .offset: try await rows("SELECT id FROM sales \(order) OFFSET 5")
            case .keyset: try await rows("SELECT id FROM sales WHERE (created_at, id) < ('\(last[1])', \(last[0])) \(order)")
            case .onlyTime: try await rows("SELECT id FROM sales WHERE created_at < '\(last[1])' \(order)")
            }
            #expect(second.map(\.[0]) == turn.second.map(String.init))
        }
        #expect(turn.repeated == (cursor == .offset ? [119_996] : []))
        #expect(turn.lost == (cursor == .onlyTime ? [119_995, 119_994] : []))
    }

    @Test(arguments: FilteredTopN.Case.allCases) func theLimitWalksThatFar(_ example: FilteredTopN.Case) async throws {
        let top = FilteredTopN(example)
        try await Self.chapter16 { rows in
            _ = try await rows(example == .rightIndex ? "CREATE INDEX figura_topo ON sales (channel, status, total)" : "CREATE INDEX figura_topo ON sales (total)")
            for limit in [1, 10, 30] {
                let plan = try #require(try await Self.explain(rows, example == .atTheEnd
                    ? "SELECT id FROM sales WHERE status = 'pendente' ORDER BY created_at LIMIT \(limit)"
                    : "SELECT id FROM sales WHERE status = 'cancelada' AND channel = 'parceiro' ORDER BY total DESC LIMIT \(limit)")["Plan"] as? [String: Any])
                let scan = try #require((plan["Plans"] as? [[String: Any]])?.first)
                #expect(scan["Node Type"] as? String == "Index Scan")
                #expect((scan["Actual Rows"] as? Double ?? 0) + Double(scan["Rows Removed by Filter"] as? Int ?? 0) == Double(top.walked(limit: limit)))
                if limit == 10, example == .rare { #expect(abs(Self.pages(plan) - 11_415) <= 5) }
            }
        }
    }

    @Test func theForeignKeyIsCheckedOncePerRow() async throws {
        for indexed in [true, false] {
            try await Self.chapter16 { rows in
                if !indexed { _ = try await rows("DROP INDEX sales_user_id_idx") }
                let check = try #require(try await Self.explain(rows, "SELECT 1 FROM ONLY sales x WHERE user_id = 19991 FOR KEY SHARE OF x")["Plan"] as? [String: Any])
                #expect(Self.pages(check) == ParentDelete.pagesPerCheck(indexed: indexed))
                let json = try await rows("EXPLAIN (ANALYZE, FORMAT JSON) DELETE FROM users WHERE id > \(SalesTable.users - 10)")[0][0]
                let whole = try #require((try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])?.first)
                let trigger = try #require((whole["Triggers"] as? [[String: Any]])?.first)
                #expect((trigger["Calls"] as? NSNumber)?.intValue == 10)
            }
        }
    }

    @Test func theUsersOfTheRoundTripsExist() async throws {
        try await Self.chapter16 { rows in
            let count = try await rows("SELECT count(*) FROM users WHERE state = 'BA'"), first = try await rows("SELECT id FROM users WHERE state = 'BA' ORDER BY id LIMIT 2")
            #expect(count == [["\(RoundTrips.all.last!.users)"]])
            #expect(first == [["1"], ["11"]])
        }
    }

    @Test func theReportPlansAreTheServers() async throws {
        for (plan, indexed) in [(ReportPlan.before, false), (.after, true)] {
            try await Self.chapter16 { rows in
                if indexed { _ = try await rows("CREATE INDEX figura_report ON sales (channel, status)") }
                let node = try #require(try await Self.explain(rows, "SELECT id, total FROM sales WHERE channel = 'parceiro' AND status = 'cancelada'")["Plan"] as? [String: Any])
                #expect(plan.lines[0].text.hasPrefix(node["Node Type"] as? String ?? "?"))
                #expect(node["Actual Rows"] as? Double == Double(plan.found))
                #expect((node["Rows Removed by Filter"] as? Int ?? 0) == plan.discarded)
                #expect(Self.pages(node) == plan.pages)
                #expect(abs((node["Plan Rows"] as? Int ?? 0) - plan.estimated) <= 30)
            }
        }
    }
}
