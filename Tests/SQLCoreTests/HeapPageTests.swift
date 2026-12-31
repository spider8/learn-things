import Foundation
import Testing
@testable import SQLCore

extension DatabaseTests {
    /// Each step of the page figure, with one index and with two, against what `pageinspect` reads
    /// from the server.
    @Test(arguments: [false, true]) func theHeapPageIsTheServers(_ indexesValue: Bool) async throws {
        let c = try Self.grader(fresh: false)
        func rows(_ sql: String) async throws -> [[String]] { try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        _ = try await c.exec("CREATE SCHEMA figura; SET search_path = figura, public; CREATE TABLE hist (id int PRIMARY KEY, v text)")
        if indexesValue { _ = try await c.exec("CREATE INDEX hist_v ON hist (v)") }

        var xids: [String: Int] = ["0": 0], seen = 9
        for step in HeapPageStory(indexesValue: indexesValue).steps {
            _ = try await c.exec(step.sql)
            let page = step.page
            #expect(try await rows("SELECT lower, upper FROM page_header(get_raw_page('hist', 0))") == [["\(page.lower)", "\(page.upper)"]], "\(step.sql)")

            let items = try await rows("""
                SELECT lp_flags, lp_off, t_xmin, t_xmax, (t_ctid::text::point)[1]::int, t_infomask2 & 32768 <> 0, t_infomask2 & 16384 <> 0
                FROM heap_page_items(get_raw_page('hist', 0)) ORDER BY lp
                """)
            for xid in Set(items.flatMap { $0[2...3] }.compactMap(Int.init)).sorted() where xids["\(xid)"] == nil {
                seen += 1
                xids["\(xid)"] = seen
            }
            let found = items.map { item in
                item[0] == "1" ? ["1", item[1], "\(xids[item[2]]!)", "\(xids[item[3]]!)", item[4], item[5], item[6]] : [item[0], item[1], "", "", "", "", ""]
            }
            let expected = page.pointers.map { pointer in
                switch pointer {
                case .normal(let v): ["1", "\(v.offset)", "\(v.xmin)", "\(v.xmax)", "\(v.next)", v.heapOnly ? "t" : "f", v.hotUpdated ? "t" : "f"]
                case .redirect(let to): ["2", "\(to)", "", "", "", "", ""]
                case .unused: ["0", "0", "", "", "", "", ""]
                }
            }
            #expect(found == expected, "\(step.sql)")
            #expect(try await rows("SELECT id, v FROM hist ORDER BY id") == page.visible.map { ["\($0.row)", $0.value] })
            #expect(try await rows("SELECT (ctid::text::point)[1]::int FROM bt_page_items('hist_pkey', 1)") == page.primary.map { ["\($0.pointer)"] }, "\(step.sql)")
            if let byValue = page.byValue {
                #expect(try await rows("SELECT (ctid::text::point)[1]::int FROM bt_page_items('hist_v', 1)") == byValue.map { ["\($0.pointer)"] }, "\(step.sql)")
            }
        }
        _ = try await c.exec("DROP SCHEMA figura CASCADE; RESET search_path")
    }

    /// The `vac2` file at each step: the size and the pages with no version at all.
    @Test(arguments: FileStory.Ending.allCases) func theFileShrinksLikeTheServers(_ ending: FileStory.Ending) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("CREATE SCHEMA figura; SET search_path = figura, public; CREATE TABLE vac2 (id int PRIMARY KEY, v text NOT NULL)")
        for step in FileStory(ending).steps where !step.locked {
            _ = try await c.exec(step.sql.replacingOccurrences(of: "INSERT … SELECT …", with: "INSERT INTO vac2 SELECT g, repeat('x', 100) FROM")
                .replacingOccurrences(of: ")", with: step.sql.hasPrefix("INSERT") ? ") g" : ")"))
            let found = try await c.exec("""
                SELECT count(*), count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM heap_page_items(get_raw_page('vac2', blk::int)) WHERE lp_flags = 1))
                FROM generate_series(0, pg_relation_size('vac2') / 8192 - 1) AS blk
                """).rows[0]
            #expect(found == ["\(step.pages.count)", "\(step.empty)"], "\(step.sql)")
        }
        _ = try await c.exec("DROP SCHEMA figura CASCADE; RESET search_path")
    }

    /// Several updates, with and without `ROLLBACK`, and a `VACUUM` in the middle: the server's
    /// bits and `Heap Fetches`.
    @Test func theVisibilityMapIsTheServers() async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("""
            CREATE SCHEMA figura; SET search_path = figura, public; SET enable_seqscan = off; SET enable_bitmapscan = off;
            CREATE TABLE map (id int PRIMARY KEY, v int NOT NULL); INSERT INTO map SELECT g, 0 FROM generate_series(1, 2000) g
            """)
        _ = try await c.exec("VACUUM map")
        var map = VisibilityMap.mapa
        // (page, its line, undone); nil is the VACUUM.
        let actions: [(Int, Int, Bool)?] = [(1, 300, false), (3, 700, false), (8, 1900, false), (5, 1200, true), (0, 7, false), nil, (1, 301, false), (2, 460, false), (7, 1600, true), nil, (4, 1000, false)]
        for action in actions {
            if let (page, id, undone) = action {
                map.update(page: page, undone: undone)
                _ = try await c.exec("BEGIN; UPDATE map SET v = v + 1 WHERE id = \(id); \(undone ? "ROLLBACK" : "COMMIT")")
            } else {
                map.vacuum()
                _ = try await c.exec("VACUUM map")
            }
            let bits = try await c.exec("SELECT all_visible FROM pg_visibility_map('map') ORDER BY blkno").rows.map { $0[0] == "t" }
            #expect(bits == map.allVisible, "\(String(describing: action))")
            let plan = try await c.exec("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT count(*) FROM map").rows.compactMap { $0[0] }
            #expect(plan.contains { $0.hasSuffix("Heap Fetches: \(map.heapFetches)") }, "\(String(describing: action)): \(map.heapFetches) \(plan)")
            map.read()
        }
        _ = try await c.exec("RESET enable_seqscan; RESET enable_bitmapscan; DROP SCHEMA figura CASCADE; RESET search_path")
    }
}
