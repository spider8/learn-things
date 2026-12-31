import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// Parts 3 and 4 in the lab: SQLite reads the -wal the database writes, queries return the same
/// rows as SQLite's, two connections see their snapshots, Power failure and Challenges pass with
/// the reference.

private func run(_ engine: PocketEngine, _ sql: String, on connection: String = "A") async throws -> CommandResult {
    switch await engine.exec(sql, connection: connection, language: .en) {
    case .result(let result): return result
    case let other: throw Failure.unexpected("\(sql): \(other)")
    }
}

private enum Failure: Error { case unexpected(String) }

private func opened() async -> PocketEngine {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .en)
    return engine
}

@Test func sqliteReadsTheLog() async throws {
    let engine = await opened()
    #expect(try await run(engine, "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)").ok)
    #expect(try await run(engine, ".fill customer 200").ok)
    #expect(try await run(engine, "PRAGMA journal_mode = WAL").ok)
    #expect(try await run(engine, ".fill customer 50").ok)
    #expect(try await run(engine, "UPDATE customer SET balance = balance + 1 WHERE id < 20").ok)
    #expect(try await run(engine, "DELETE FROM customer WHERE id > 240").ok)

    let overview = try #require(await engine.overview())
    #expect(overview.isWAL)
    #expect((overview.frames ?? 0) > 0)
    #expect(overview.pages.contains { $0.inWal == true })
    let wal = try #require(await engine.wal())
    #expect(wal.frames.count == overview.frames)
    #expect(wal.frames.contains { $0.isCommit })

    let query = "SELECT count(*), sum(balance), min(name) FROM customer"
    let ours = try await run(engine, query)
    let bytes = try #require(await engine.bytes())
    let log = try #require(await engine.walBytes())
    let report = try await SQLiteCheck.run(bytes: bytes, wal: log, tables: ["customer"], query: query).get()
    #expect(report.isOK, "\(report.integrity)")
    #expect(report.counts == (await engine.counts()))
    guard case .rows(let theirs) = report.query else {
        Issue.record("sqlite3 did not run the query: \(String(describing: report.query))")
        return
    }
    #expect(SQLiteCheck.sameRows(ours.rows ?? [], theirs, ordered: true), "\(ours.rows ?? []) × \(theirs)")

    // After the checkpoint the log is fully copied, and the file alone is enough.
    #expect(try await run(engine, "PRAGMA wal_checkpoint").ok)
    let alone = try await SQLiteCheck.run(bytes: try #require(await engine.bytes()), tables: ["customer"]).get()
    #expect(alone.isOK)
    #expect(alone.counts == report.counts)
}

/// Each query runs on the pieces and on sqlite3, and the rows match: in order when there is an ORDER BY.
@Test func queriesReturnWhatSQLiteReturns() async throws {
    let engine = await opened()
    for sql in [
        "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
        ".fill customer 300",
        "CREATE INDEX customer_name ON customer(name)",
        "CREATE TABLE visit (id INTEGER PRIMARY KEY, customer INTEGER, amount INTEGER)",
        "INSERT INTO visit VALUES (1, 4, 10), (2, 4, 25), (3, 9, 7), (4, 300, 1), (5, 301, 99), (6, 150, 12)",
    ] {
        #expect(try await run(engine, sql).ok, "\(sql)")
    }
    let queries = [
        "SELECT * FROM customer WHERE id = 42",
        "SELECT id, name FROM customer WHERE id >= 100 AND id < 110 ORDER BY id DESC",
        "SELECT name FROM customer WHERE name = 'ana 7'",
        "SELECT count(*), max(balance) FROM customer WHERE balance > 50",
        "SELECT c.name, v.amount FROM visit v JOIN customer c ON c.id = v.customer ORDER BY v.amount",
        "SELECT customer, count(*), sum(amount) FROM visit GROUP BY customer",
        "SELECT id FROM customer ORDER BY name LIMIT 5",
        "SELECT v.id, c.id FROM visit v JOIN customer c ON c.balance > v.amount * 9 ORDER BY v.id, c.id LIMIT 30",
    ]
    let bytes = try #require(await engine.bytes())
    for sql in queries {
        let ours = try await run(engine, sql)
        #expect(ours.ok, "\(sql): \(ours.error ?? "")")
        let report = try await SQLiteCheck.run(bytes: bytes, tables: [], query: sql).get()
        guard case .rows(let theirs) = report.query else {
            Issue.record("\(sql): \(String(describing: report.query))")
            continue
        }
        #expect(SQLiteCheck.sameRows(ours.rows ?? [], theirs, ordered: sql.contains("ORDER BY")), "\(sql)")
    }
}

@Test func twoConnectionsReadTheirOwnSnapshots() async throws {
    let engine = await opened()
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT)").ok)
    #expect(try await run(engine, ".fill t 40").ok)
    let b = try await run(engine, "SELECT count(*) FROM t", on: "B")
    #expect(!b.ok, "connection B only exists in WAL mode")

    #expect(try await run(engine, "PRAGMA journal_mode = WAL").ok)
    #expect(try await run(engine, "BEGIN").ok)
    let deleted = try await run(engine, "DELETE FROM t WHERE id <= 10")
    #expect(deleted.openA == true)
    #expect(try await run(engine, "SELECT count(*) FROM t").rows == [[.number(30)]])
    #expect(try await run(engine, "SELECT count(*) FROM t", on: "B").rows == [[.number(40)]], "B does not see what A has not committed")

    let busy = try await run(engine, "INSERT INTO t VALUES (100, 'b')", on: "B")
    #expect(!busy.ok)
    #expect(busy.error?.contains("database is locked") == true, "\(busy.error ?? "")")

    #expect(try await run(engine, "COMMIT").ok)
    #expect(try await run(engine, "SELECT count(*) FROM t", on: "B").rows == [[.number(30)]])
}

@MainActor private final class Progress {
    var totals: [Int] = []
    nonisolated init() {}
}

/// With the log, every cut survives; without it, some cut during the inserts breaks the file.
@Test func everyCutSurvivesWithTheLog() async throws {
    let engine = await opened()
    for scenario in CrashScenario.allCases {
        let recording = try #require(await engine.crashRecord(scenario, mode: .wal, language: .pt))
        #expect(recording.error == nil)
        #expect(recording.ops.contains { $0.isWAL && $0.isSync })
        let summary = try #require(await engine.crashAll(language: .en))
        #expect(summary.survived == summary.total, "\(scenario): \(String(describing: summary.firstFailure))")
    }
    let off = try #require(await engine.crashRecord(.inserts, mode: .off, language: .pt))
    #expect(!off.ops.contains { $0.isWAL })
    let seen = Progress()
    let summary = try #require(await engine.crashAll(language: .pt) { seen.totals.append($0.total) })
    #expect(summary.total == (off.ops.count + 1) * 3 && summary.total == summary.expected)
    #expect(await seen.totals == Array(stride(from: 3, through: summary.total, by: 3)))
    let failure = try #require(summary.firstFailure)
    #expect(summary.survived < summary.total)

    // The cut that broke, reopened and checked: the verdict says what failed, in Portuguese.
    let verdict = try #require(await engine.crashCut(failure.point, lose: failure.lose, torn: failure.torn, language: .pt))
    #expect(!verdict.survived)
    #expect(verdict.outcome == "broken")
    #expect(failure.problem?.hasSuffix(".") == true)
}

/// Without the log, a cut in the middle of a transfer loses money, and the verdict says from which
/// account. sqlite3 finds the same file intact: it checks the structure, not the balances.
@Test func aBrokenTransferSaysWhichBalancesAreWrong() async throws {
    let engine = await opened()
    let recording = try #require(await engine.crashRecord(.transfer, mode: .off, language: .pt))
    var damage: CrashVerdict.Damage?
    for point in 0...recording.ops.count where damage == nil {
        damage = try #require(await engine.crashCut(point, lose: false, torn: false, language: .pt)).damage
    }
    let found = try #require(damage)
    #expect(found.rows == [.init(id: 2, expected: .number(100), found: .number(70))])
    #expect(found.expectedSum == 6000 && found.foundSum == 5970)
    let files = try #require(await engine.crashFiles())
    #expect(try await SQLiteCheck.run(bytes: files.db, wal: files.wal, tables: ["account"]).get().isOK)
    #expect(try #require(await engine.crashCut(0, lose: false, torn: false, language: .pt)).damage == nil)
}

/// In the middle of a commit with the log, the two files left behind pass integrity_check.
@Test func aCutInTheLogIsReadableBySQLite() async throws {
    let engine = await opened()
    let recording = try #require(await engine.crashRecord(.transfer, mode: .wal, language: .pt))
    let commit = try #require(recording.commits.dropFirst().first)
    for point in [commit.after - 1, commit.after] {
        let verdict = try #require(await engine.crashCut(point, lose: false, torn: true, language: .en))
        #expect(verdict.survived)
        let files = try #require(await engine.crashFiles())
        let report = try await SQLiteCheck.run(bytes: files.db, wal: files.wal, tables: ["account"]).get()
        #expect(report.isOK, "\(point): \(report.integrity)")
        #expect(report.counts == ["account": 60])
    }
}

@Test func challengesPassWithTheReference() async throws {
    let engine = await opened()
    for id in ChallengeID.allCases {
        let result = try #require(await engine.challenge(id, language: .en))
        #expect(result.correct, "\(id): \(result.error ?? "")")
        #expect(result.passed != id.beyondTheCourse, "\(id): \(result.reads) of \(result.budget)")
    }
}

/// The range challenge has a way out: the rules of checkpoint 12, plus one more calculation when
/// there are statistics, pass it and keep passing the checkpoint.
@Test func aPlannerThatComparesCostsPassesTheRangeChallenge() async throws {
    let planner = try #require(checkpoint("planner", .en))
    let rule = "?? indexes.find(i => on(position(i)).length > 0);"
    #expect(planner.solution.contains(rule))
    let code = planner.solution.replacing(rule, with: """
    ?? indexes.find(i => {
        const range = on(position(i));
        if (range.length === 0) return false;
        const { low, high } = bounds(range);
        const rows = estimateRows(i, low, high), pages = tablePages(table);
        return covers(i) || rows === null || pages === null || rows < pages;
      });
    """)
    let outcomes = try #require(await results(planner, code, language: .en))
    #expect(outcomes.allSatisfy { $0.outcome == .passed })
    let lab = PocketEngine(sources: sources)
    let mine = MinePiece(file: SourceFile(name: planner.id, code: code), names: planner.pieces)
    #expect(await lab.open(bytes: nil, mine: [mine], language: .en) == .opened)
    for id in ChallengeID.allCases {
        let result = try #require(await lab.challenge(id, language: .en))
        #expect(result.passed, "\(id): \(result.reads) of \(result.budget), \(result.error ?? "")")
    }
}

@Test func sqliteQuoteOutputIsParsed() {
    let rows = SQLiteCheck.parseQuote("1,'it''s, ok',NULL,2.5\n-3,'',X'00',7\n")
    #expect(rows == [
        [.number(1), .string("it's, ok"), .null, .number(2.5)],
        [.number(-3), .string(""), .string("X'00'"), .number(7)],
    ])
    #expect(SQLiteCheck.sameRows([[.number(1)], [.number(2)]], [[.number(2)], [.number(1)]], ordered: false))
    #expect(!SQLiteCheck.sameRows([[.number(1)], [.number(2)]], [[.number(2)], [.number(1)]], ordered: true))
    #expect(SQLiteCheck.sameRows([[.number(0.1 + 0.2)]], [[.number(0.3)]], ordered: true))
}
