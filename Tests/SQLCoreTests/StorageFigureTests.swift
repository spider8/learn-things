import Foundation
import Testing
@testable import SQLCore

/// The figures of chapter 22 against what the text says and against the server.
struct StorageStoryTests {
    /// The LSNs of a server taken down with `pg_ctl stop -m immediate`: WAL inserted, WAL on disk,
    /// the page in memory and in the file.
    @Test func theCrashIsTheOneThatHappened() {
        let story = CrashStory(crash: .open, written: false)
        let expected: [(CrashStory.Phase, Int, Int, Int?, Int)] = [
            (.checkpoint, 0xAF08, 0xAF08, 0xADB8, 0xADB8), (.transaction(1), 0xAF78, 0xAF78, 0xAF50, 0xADB8),
            (.transaction(2), 0xAFE8, 0xAFE8, 0xAFC0, 0xADB8), (.transaction(3), 0xB030, 0xAFE8, 0xB030, 0xADB8),
            (.crashed, 0xAFE8, 0xAFE8, nil, 0xADB8), (.redo(1), 0xAFE8, 0xAFE8, 0xAF50, 0xADB8),
            (.redo(2), 0xAFE8, 0xAFE8, 0xAFC0, 0xADB8), (.open, 0xAFE8, 0xAFE8, 0xAFC0, 0xADB8),
        ]
        #expect(story.moments.count == expected.count)
        for (moment, want) in zip(story.moments, expected) {
            #expect(moment.phase == want.0 && moment.inserted == want.1 && moment.flushed == want.2 && moment.memory?.lsn == want.3 && moment.file.lsn == want.4)
        }
    }

    /// What a query saw after each of the crashes, and what redo skipped.
    @Test func theRecoveryKeepsWhatWasOnDisk() {
        func end(_ crash: CrashStory.Crash, _ written: Bool) -> (seen: [Int], lost: [Int], redone: [CrashStory.Redo]) {
            let story = CrashStory(crash: crash, written: written), last = story.moments.last!
            return (CrashStory.visible(last.memory!, committed: last.committed), story.lost, last.redone)
        }
        #expect(end(.first, false).seen == [110, 200])
        #expect(end(.second, false).seen == [110, 220])
        #expect(end(.open, false).seen == [110, 220] && end(.open, false).lost.isEmpty)
        #expect(end(.open, true).seen == [110, 220])
        #expect(end(.open, true).redone == [.skipped, .noted, .skipped, .noted, .skipped])
        #expect(end(.asynchronous, false).seen == [110, 220] && end(.asynchronous, false).lost == [3])
        #expect(end(.asynchronous, true).seen == [111, 220] && end(.asynchronous, true).lost.isEmpty)
    }

    @Test func theHandEvictsInTheOrderTheTextSays() {
        var pool = ClockSweep(), evicted: [String] = [], wrote: [Bool] = []
        for _ in 0..<11 {
            pool.scan(ring: false)
            guard case .replaced(_, let page, _, let dirty) = pool.last else { continue }
            evicted.append(page)
            wrote.append(dirty)
        }
        #expect(Array(evicted.prefix(4)) == ["items 7", "accounts 0", "orders 3", "accounts 1"])
        #expect(wrote.firstIndex(of: true) == 2)
        #expect(evicted.last == "pg_class 0" && pool.survivors == 0)

        var ring = ClockSweep()
        for _ in 0..<24 { ring.scan(ring: true) }
        #expect(ring.survivors == 4)
    }

    @Test func anImageMendsATornPage() {
        for enabled in [true, false] {
            var story = PageImages(enabled: enabled)
            for page in [4, 4, 9] { story.update(page) }
            #expect(story.images == (enabled ? 2 : 0) && story.records == 3)
            story.cutPower()
            story.recover()
            #expect(story.accident == (enabled ? .repaired(4) : .refused(4)))
        }
    }
}

extension DatabaseTests {
    /// How far an `UPDATE` and a `COMMIT` advance in the WAL, and the `pd_lsn` left on the page.
    @Test func theCrashRecordsAreTheServers() async throws {
        let s = try await Sessions(["A"], setup: "CREATE TABLE cr (id int, v int); INSERT INTO cr VALUES (1, 100), (2, 200)")
        _ = try await s.run("A", "UPDATE cr SET v = 110 WHERE id = 1")
        let start = try await s.watcher.exec("SELECT pg_current_wal_insert_lsn()").rows[0][0]!
        _ = try await s.run("A", "UPDATE cr SET v = 220 WHERE id = 2")
        let found = try await s.watcher.exec("""
            SELECT record_type, end_lsn - start_lsn, end_lsn = (SELECT lsn FROM page_header(get_raw_page('cr', 0)))
            FROM pg_get_wal_records_info('\(start)', pg_current_wal_lsn()) WHERE resource_manager IN ('Heap', 'Transaction')
            """).rows.map { $0.map { $0 ?? "" } }
        let records = CrashStory(crash: .second, written: false).records.suffix(2)
        #expect(found.map { $0[1] } == records.map { "\($0.end - $0.start)" })
        #expect(found.map { $0[2] } == ["t", "f"])
        try await s.close()
    }

    @Test func theTupleLayoutIsTheServers() async throws {
        typealias Column = TupleLayout.Column
        let c = try Self.grader(fresh: true)
        func literal(_ column: Column, null: Bool) -> String {
            let value = switch column.type { case "boolean": "true"; case "uuid": "gen_random_uuid()"; case "timestamptz": "now()"; default: "1" }
            return (null ? "NULL" : value) + "::" + column.type
        }
        let ninth = Column.bool("i")
        // The two tables, the rows of `c22-x10` and the nulls with eight and nine columns.
        let cases: [([Column], Set<String>)] = [
            (TupleLayout.bad, []), (TupleLayout.good, []), (TupleLayout.bad, ["d"]), (TupleLayout.good + [ninth], []), (TupleLayout.good + [ninth], ["i"]), (TupleLayout.bad + [ninth], ["a", "d"]),
            ([.bool("a"), .bigint("b")], []), ([.bigint("b"), .bool("a")], []), ([.bool("a"), .bigint("b"), .bool("c"), .bigint("d")], []),
            ([.bigint("b"), .bigint("d"), .bool("a"), .bool("c")], []), ([.smallint("a"), .int("b")], []), ([.int("a")], []), ([.uuid("a")], []),
        ]
        for (columns, nulls) in cases {
            let row = columns.map { literal($0, null: nulls.contains($0.name)) }.joined(separator: ", ")
            let bytes = try await c.exec("SELECT pg_column_size(ROW(\(row)))").rows[0][0]
            #expect(bytes == "\(TupleLayout(columns, nulls: nulls).bytes)", "ROW(\(row))")
        }
        for (table, columns) in [("bad", TupleLayout.bad), ("good", TupleLayout.good)] {
            let layout = TupleLayout(columns)
            let real = try await c.exec("SELECT pg_relation_size('c22.\(table)') / 8192, (SELECT count(*) FROM heap_page_items(get_raw_page('c22.\(table)', 0)))").rows[0]
            #expect(real == ["\(layout.pages(rows: 20_000))", "\(layout.perPage)"])
        }
    }

    @Test func thePageHeaderIsTheServers() async throws {
        let c = try Self.grader(fresh: true)
        func header(_ page: Int) async throws -> [String?] {
            try await c.exec("SELECT lower, upper, flags FROM page_header(get_raw_page('c22.accounts', \(page)))").rows[0]
        }
        var last = PageHeader.last
        #expect(try await header(0) == ["\(PageHeader.full.lower)", "\(PageHeader.full.upper)", "4"])
        #expect(try await header(12) == ["\(last.lower)", "\(last.upper)", "4"])
        _ = try await c.exec("BEGIN; INSERT INTO c22.accounts VALUES (2001, 1000, 'titular 2001')")
        last.insert()
        #expect(try await header(12) == ["\(last.lower)", "\(last.upper)", "0"])
        _ = try await c.exec("ROLLBACK")
    }

    @Test(arguments: ToastPath.Strategy.allCases) func theToastPathIsTheServers(_ strategy: ToastPath.Strategy) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("""
            BEGIN; SET LOCAL search_path = c22, public; CREATE TABLE figura_docs (LIKE docs INCLUDING ALL);
            ALTER TABLE figura_docs ALTER body SET STORAGE \(strategy.rawValue); INSERT INTO figura_docs SELECT id, title, body || '' FROM docs
            """)
        let rows = try await c.exec("""
            SELECT d.id, pg_column_size(body), i.lp_len, coalesce(k.chunks, 0)
            FROM figura_docs d LEFT JOIN chunks_toast('figura_docs') k ON k.chunk_id = pg_column_toast_chunk_id(body),
                 LATERAL heap_page_items(get_raw_page('figura_docs', (d.ctid::text::point)[0]::int)) i
            WHERE i.lp = (d.ctid::text::point)[1] ORDER BY d.id
            """).rows.map { $0.map { $0 ?? "" } }
        _ = try await c.exec("ROLLBACK")
        #expect(rows == ToastPath.documents.map { document in
            let path = ToastPath(document, strategy: strategy)
            return ["\(document.id)", "\(path.stored)", "\(path.tuple)", "\(path.chunks)"]
        })
    }

    /// The nodes of the figure's branch, read from the FSM page. The top of the branch is node 255.
    @Test func theFreeSpaceTreeIsTheServers() async throws {
        let s = try await Sessions([], setup: """
            CREATE TABLE vis_demo (id int PRIMARY KEY, txt text NOT NULL);
            INSERT INTO vis_demo SELECT g, repeat('v', 60) FROM generate_series(1, 1000) g; DELETE FROM vis_demo WHERE id % 3 = 0
            """)
        _ = try await s.watcher.exec("VACUUM vis_demo")
        let found = try await s.watcher.exec("SELECT m[1], m[2] FROM regexp_matches(fsm_page_contents(get_raw_page('vis_demo', 'fsm', 2)), '(\\d+): (\\d+)', 'g') m").rows
        let real = Dictionary(uniqueKeysWithValues: found.map { (Int($0[0]!)!, Int($0[1]!)!) })
        var numbers = [255]
        for node in 1..<FreeSpaceTree.demo.nodes.count { numbers.append(2 * numbers[(node - 1) / 2] + (node % 2 == 1 ? 1 : 2)) }
        #expect(numbers.map { real[$0] ?? 0 } == FreeSpaceTree.demo.nodes)
        #expect([0, 1, 3, 7, 15, 31, 63, 127].allSatisfy { real[$0] == 194 })
        try await s.close()
    }

    /// One image per page on the first pass after the checkpoint, and none on the second.
    @Test func theImagesAreTheServers() async throws {
        let s = try await Sessions(["A"], setup: "CREATE TABLE accounts (LIKE c22.accounts INCLUDING ALL); INSERT INTO accounts SELECT * FROM c22.accounts ORDER BY id")
        _ = try await s.watcher.exec("CHECKPOINT")
        var images: [String?] = []
        for _ in 0..<2 {
            let start = try await s.watcher.exec("SELECT pg_current_wal_insert_lsn()").rows[0][0]!
            _ = try await s.run("A", "UPDATE accounts SET balance = balance WHERE id % 10 = 0")
            images.append(try await s.watcher.exec("""
                SELECT count(*) FROM pg_get_wal_block_info('\(start)', pg_current_wal_lsn())
                WHERE block_fpi_length > 0 AND relfilenode = pg_relation_filenode('accounts') AND relforknumber = 0
                """).rows[0][0])
        }
        #expect(images == ["\(PageImages.count)", "0"])
        try await s.close()
    }
}
