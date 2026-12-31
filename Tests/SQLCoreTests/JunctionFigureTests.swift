import Foundation
import Testing
@testable import SQLCore

struct GapStoryTests {
    /// Only InnoDB in `REPEATABLE READ` locks the gap, and that is what keeps the new row from
    /// showing up in the second read.
    @Test func onlyOneOfTheFourHoldsTheGap() {
        for engine in GapStory.Engine.allCases {
            for level in GapStory.Level.allCases {
                let free = GapStory(engine, level, hour: 10)
                #expect(free.waits == (engine == .innodb && level == .repeatableRead))
                #expect((free.secondRead == GapStory.booked) == (level == .repeatableRead))
                #expect(GapStory(engine, level, hour: 11).waits)
                for hour in GapStory.hours { #expect(GapStory(engine, level, hour: hour).script.moments.last!.waiting.isEmpty) }
            }
        }
    }
}

extension DatabaseTests {
    @Test(arguments: GapStory.Level.allCases, GapStory.hours)
    func postgresLeavesTheGapOpen(level: GapStory.Level, hour: Int) async throws {
        let story = GapStory(.postgres, level, hour: hour)
        let s = try await Sessions(["A", "B"], setup: """
            CREATE TABLE bookings (room int, hour int, who text, PRIMARY KEY (room, hour));
            INSERT INTO bookings VALUES (1, 9, 'Ana'), (1, 11, 'Bruno'), (1, 14, 'Carla')
            """)
        let read = "SELECT hour FROM bookings WHERE room = 1 AND hour BETWEEN 9 AND 14 FOR UPDATE"
        _ = try await s.run("A", "BEGIN ISOLATION LEVEL \(level == .repeatableRead ? "REPEATABLE READ" : "READ COMMITTED")")
        #expect(try await s.run("A", read).count == 3)
        try await s.send("B", story.script.steps[1].sql)
        #expect(try await s.blockers(of: "B") == (story.waits ? ["A"] : []))
        #expect(try await s.run("A", read).map { Int($0[0]!)! }.sorted() == story.secondRead)
        _ = try await s.run("A", "COMMIT")
        _ = try await s.running["B"]!.value
        #expect(try await s.watcher.exec("SELECT hour FROM bookings ORDER BY hour").rows.map { Int($0[0]!)! } == story.rows(at: 3))
        try await s.close()
    }

    /// The two waits of `CREATE INDEX CONCURRENTLY`, the marks in the catalog and what each
    /// cancellation leaves behind.
    @Test(arguments: IndexBuildStory.Cancel.allCases)
    func indexIsBuiltInTwoReads(cancel: IndexBuildStory.Cancel) async throws {
        let story = IndexBuildStory(cancel: cancel)
        let s = try await Sessions(["A", "B", "C", "D"], setup: """
            CREATE TABLE products (id int); CREATE TABLE orders (id int, status text DEFAULT 'novo');
            INSERT INTO orders SELECT generate_series(1, 5)
            """)
        func flags() async throws -> [String?] {
            try await s.watcher.exec("SELECT i.indisready, i.indisvalid FROM pg_index i WHERE i.indrelid = 'orders'::regclass").rows.first ?? []
        }
        func expected(_ step: Int) -> [String?] { let m = story.moments[step]; return m.exists ? [m.ready ? "t" : "f", m.valid ? "t" : "f"] : [] }
        func insert(_ row: Int) async throws { _ = try await s.run("C", "INSERT INTO orders VALUES (\(row))") }
        func stop() async throws {
            _ = try await s.watcher.exec("SELECT pg_cancel_backend(\(s.pids["B"]!))")
            await #expect(throws: (any Error).self) { try await s.running["B"]!.value }
        }

        _ = try await s.run("D", story.script.steps[0].sql)
        _ = try await s.run("A", "BEGIN; INSERT INTO orders VALUES (6)")
        #expect(try await flags() == expected(1))
        try await s.send("B", story.script.steps[2].sql)
        #expect(try await s.blockers(of: "B") == ["A"])
        #expect(try await s.event(of: "B") == "virtualxid")
        #expect(try await flags() == expected(2))
        try await insert(7)
        if cancel == .first {
            try await stop()
            try await insert(8)
        } else {
            _ = try await s.run("A", "COMMIT")
            for _ in 0..<500 where try await s.blockers(of: "B") != ["D"] { try await Task.sleep(for: .milliseconds(10)) }
            #expect(try await s.blockers(of: "B") == ["D"])
            #expect(try await s.event(of: "B") == "virtualxid")
            #expect(try await flags() == expected(7))
            if cancel == .last {
                try await stop()
                try await insert(10)
            } else {
                _ = try await s.run("D", "COMMIT")
                _ = try await s.running["B"]!.value
            }
        }
        #expect(try await flags() == expected(story.moments.count - 1))
        try await s.close()
    }

    /// Readers wait for a plain refresh and don't wait for the concurrent one; one swaps the file,
    /// the other bloats the one it has.
    @Test func refreshSwapsOrPatches() async throws {
        let s = try await Sessions(["A", "B"], setup: """
            CREATE TABLE sales (id int PRIMARY KEY, day int, value int);
            INSERT INTO sales SELECT n, n % \(RefreshStory.rows), 10 FROM generate_series(1, 80000) n;
            CREATE MATERIALIZED VIEW mv AS SELECT day, 1 AS store, sum(value) AS revenue, count(*) AS sales FROM sales GROUP BY day;
            CREATE UNIQUE INDEX ON mv (day, store)
            """)
        func number(_ sql: String) async throws -> Int { Int(try await s.watcher.exec(sql).rows[0][0]!)! }
        let file = "SELECT pg_relation_filenode('mv')", pages = "SELECT pg_relation_size('mv') / 8192"
        for mode in RefreshStory.Mode.allCases {
            let story = RefreshStory(mode, view: "mv")
            _ = try await s.watcher.exec("UPDATE sales SET value = value + 1")
            let before = (file: try await number(file), pages: try await number(pages))
            _ = try await s.run("A", "BEGIN; REFRESH MATERIALIZED VIEW\(mode == .concurrently ? " CONCURRENTLY" : "") mv")
            try await s.send("B", "SELECT revenue FROM mv WHERE day = 1")
            #expect(try await s.blockers(of: "B") == (story.script.moments[1].waiting["B"] == nil ? [] : ["A"]))
            _ = try await s.run("A", "COMMIT")
            _ = try await s.running["B"]!.value
            #expect((try await number(file) != before.file) == (mode == .swap))
            #expect((try await number(pages) > before.pages) == (mode == .concurrently))
        }
        try await s.close()
    }
}
