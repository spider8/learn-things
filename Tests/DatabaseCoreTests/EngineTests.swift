import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// The lab: the engine opens a file, runs statements and the real SQLite reads what it writes. One
/// engine per test: the database state lives in it.

private func run(_ engine: PocketEngine, _ sql: String, language: AppLanguage = .en) async throws -> CommandResult {
    switch await engine.exec(sql, language: language) {
    case .result(let result): return result
    case let other: throw Failure.unexpected("\(sql): \(other)")
    }
}

private enum Failure: Error { case unexpected(String) }

private func minePieces(_ language: AppLanguage, code: (Checkpoint) -> String = \.solution) -> [MinePiece] {
    allCheckpoints(language).map { MinePiece(file: SourceFile(name: $0.id, code: code($0)), names: $0.pieces) }
}

/// Creates, fills, indexes, queries and deletes; then sqlite3 checks the file.
private func exercise(_ engine: PocketEngine) async throws {
    #expect(try await run(engine, "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)").ok)
    #expect(try await run(engine, ".fill customer 600").ok)
    #expect(try await run(engine, "CREATE INDEX customer_name ON customer(name)").ok)
    let byID = try await run(engine, "SELECT * FROM customer WHERE id = 42")
    #expect(byID.total == 1)
    #expect(byID.plan?.contains { $0.contains("INTEGER PRIMARY KEY") } == true)
    #expect(byID.events.contains { $0.kind == "hit" || $0.kind == "miss" })
    let deleted = try await run(engine, "DELETE FROM customer WHERE id < 300")
    #expect(deleted.ok)
    let left = try await run(engine, "SELECT id FROM customer")
    #expect(left.total == 301)
}

@Test func referenceFileOpensInSQLite() async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    try await exercise(engine)
    let overview = try #require(await engine.overview())
    #expect(overview.schema.map(\.name) == ["customer", "customer_name"])
    #expect(overview.pageCount > 10)
    #expect(overview.freeCount > 0, "DELETE gives pages back to the free list")

    let bytes = try #require(await engine.bytes())
    #expect(bytes.count == overview.pageCount * 4096)
    let ours = await engine.counts()
    #expect(ours == ["customer": 301])
    let report = try await SQLiteCheck.run(bytes: bytes, tables: ["customer"]).get()
    #expect(report.isOK, "\(report.integrity)")
    #expect(report.counts == ours)
}

/// With the solutions in place of the reference pieces, the file comes out the same, byte for byte.
/// The step-by-step view shows the first 600 steps; the counts are for the whole statement.
@Test func countsCoverTheWholeCommand() async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    _ = try await run(engine, "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)")
    let filled = try await run(engine, ".fill customer 1500")
    #expect(filled.events.count == 600)
    #expect(filled.eventsDropped > 0)
    let table = try #require(await engine.overview()?.schema.first { $0.name == "customer" })
    let tree = try #require(await engine.tree(table.root))
    let leaves = try #require(tree.levels.last)
    #expect(leaves.count > 4)
    #expect(filled.splits == leaves.count - 1)
    #expect(Set(filled.touched).isSuperset(of: tree.levels.flatMap { $0.map(\.page) }))
}

/// Each frame written to the log says which page it holds.
@Test func frameWritesNameTheirPage() async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    _ = try await run(engine, "PRAGMA journal_mode = WAL")
    let created = try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY)")
    let pages = created.events.filter { $0.kind == "wal-write" }.map(\.page)
    #expect(pages.first == .some(nil), "the first write is the log header")
    #expect(Set(pages.dropFirst()) == [1, 2])
}

@Test func studentPiecesMakeTheSameFile() async throws {
    let reference = PocketEngine(sources: sources)
    let mine = PocketEngine(sources: sources)
    #expect(await reference.open(bytes: nil, mine: [], language: .en) == .opened)
    #expect(await mine.open(bytes: nil, mine: minePieces(.pt), language: .pt) == .opened)
    try await exercise(reference)
    try await exercise(mine)
    let a = try #require(await reference.bytes())
    let b = try #require(await mine.bytes())
    #expect(a == b)
}

@Test func pageAndTreeDescribeTheFile() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .en)
    try await exercise(engine)
    let overview = try #require(await engine.overview())
    let table = try #require(overview.schema.first { !$0.isIndex })
    let tree = try #require(await engine.tree(table.root))
    #expect(tree.levels.count >= 2)
    #expect(tree.pageKind == .tableInterior)
    #expect(tree.levels.last!.allSatisfy { $0.pageKind == .tableLeaf })

    let leaf = try #require(await engine.page(tree.levels.last![0].page))
    #expect(leaf.pageKind == .tableLeaf)
    #expect(leaf.bytes.count == 4096)
    #expect(leaf.cells.count == leaf.cellCount)
    #expect(leaf.pointersEnd <= leaf.contentStart)

    let first = try #require(await engine.page(1))
    #expect(first.start == 100)
    #expect(Array(first.bytes.prefix(16)) == Array("SQLite format 3\0".utf8))

    let free = try #require(overview.pages.first { $0.pageKind == .free })
    #expect(free.owner == nil)
}

/// A file SQLite wrote opens in the lab and stays readable after the lab writes to it.
@Test func opensAFileSQLiteWrote() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pocket-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appendingPathComponent("theirs.db")
    let sqlite = Process()
    sqlite.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
    sqlite.arguments = [file.path, """
        PRAGMA page_size=4096; CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT) STRICT;
        WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 500)
        INSERT INTO t SELECT i, 'row ' || i FROM n;
        """]
    try sqlite.run()
    sqlite.waitUntilExit()
    #expect(sqlite.terminationStatus == 0)

    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: try Data(contentsOf: file), mine: [], language: .en) == .opened)
    #expect(try await run(engine, "SELECT name FROM t WHERE id = 250").rows?.first?.first == .string("row 250"))
    #expect(try await run(engine, "INSERT INTO t VALUES (501, 'ours')").ok)
    let bytes = try #require(await engine.bytes())
    let report = try await SQLiteCheck.run(bytes: bytes, tables: ["t"]).get()
    #expect(report.isOK, "\(report.integrity)")
    #expect(report.counts == ["t": 501])
}

@Test func sqlErrorsComeInTheStudentsLanguageAndChangeNothing() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT)", language: .pt).ok)
    #expect(try await run(engine, "INSERT INTO t VALUES (1, 'a')", language: .pt).ok)
    let before = await engine.bytes()

    let duplicate = try await run(engine, "INSERT INTO t VALUES (2, 'b'), (1, 'c')", language: .pt)
    #expect(!duplicate.ok)
    #expect(duplicate.error == "já existe uma linha com o rowid 1 (UNIQUE constraint failed)")
    #expect(duplicate.sqlError == true)
    let large = try await run(engine, "INSERT INTO t VALUES (3, '\(String(repeating: "x", count: 5000))')", language: .pt)
    #expect(large.error == "a linha não cabe numa página")
    #expect(await engine.bytes() == before, "the statement that failed halfway does not leave row 2")
    #expect(await engine.counts() == ["t": 1])

    let missing = try await run(engine, "SELECT * FROM nada", language: .pt)
    #expect(missing.sqlError == true)
    #expect(missing.error?.contains("tabela") == true, "\(missing.error ?? "")")
}

/// SQL that SQLite accepts and this database doesn't is refused by name, not as a syntax error. A
/// `LEFT JOIN` once ran as a plain join, with `LEFT` as an alias.
@Test(arguments: [
    ("DROP TABLE t", "DROP"), ("VACUUM", "VACUUM"), ("CREATE VIEW v AS SELECT * FROM t", "VIEW"),
    ("SELECT DISTINCT v FROM t", "DISTINCT"), ("SELECT * FROM t LEFT JOIN u ON t.id = u.id", "LEFT"),
    ("SELECT * FROM t WHERE v LIKE 'a'", "LIKE"), ("SELECT id FROM t UNION SELECT id FROM u", "UNION"),
])
func unsupportedSQLSaysSo(sql: String, word: String) async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT)", language: .pt).ok)
    #expect(try await run(engine, "CREATE TABLE u (id INTEGER PRIMARY KEY, v TEXT)", language: .pt).ok)
    #expect(try await run(engine, sql, language: .pt).error == "o Banco de bolso não aceita \(word)")
    #expect(try await run(engine, sql, language: .en).error == "the Pocket Database does not support \(word)")
}

@Test func anOpenQuoteSaysSo() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    #expect(try await run(engine, "SELECT 'ana", language: .pt).error == "falta a aspa que fecha o texto que começa em 'ana")
    #expect(try await run(engine, "SELEC 1", language: .pt).error == "perto de \"SELEC\": erro de sintaxe")
}

/// Without STRICT, the column converts what it can and keeps the rest; with STRICT, what doesn't
/// fit is refused, in the learner's language. The learner's pieces do the same as the reference,
/// and SQLite reads the file.
@Test(arguments: [false, true])
func affinityConvertsAndStrictRefuses(mine: Bool) async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: mine ? minePieces(.pt) : [], language: .pt) == .opened)
    #expect(try await run(engine, "CREATE TABLE r (id INTEGER PRIMARY KEY, at INTEGER, temp REAL, label VARCHAR(20), raw)", language: .pt).ok)
    #expect(try await run(engine, "INSERT INTO r VALUES (' 1 ', '12', 21, 7.5, '7'), (2, 'noon', 'n/a', 7, 7)", language: .pt).ok)
    let rows = try await run(engine, "SELECT * FROM r WHERE at = '12' OR label = 7", language: .pt)
    #expect(rows.rows == [
        [.number(1), .number(12), .number(21), .string("7.5"), .string("7")],
        [.number(2), .string("noon"), .string("n/a"), .string("7"), .number(7)],
    ])
    #expect(rows.reals == [false, false, true, false, false])

    #expect(try await run(engine, "CREATE TABLE s (id INTEGER PRIMARY KEY, n INTEGER) STRICT", language: .pt).ok)
    #expect(try await run(engine, "INSERT INTO s VALUES (1, '42')", language: .pt).ok)
    let refused = try await run(engine, "INSERT INTO s VALUES (2, 'x')", language: .pt)
    #expect(refused.sqlError == true)
    #expect(refused.error?.contains("não dá para guardar um valor TEXT na coluna INTEGER s.n") == true, "\(refused.error ?? "")")
    let key = try await run(engine, "INSERT INTO r (id) VALUES ('x')", language: .pt)
    #expect(key.error?.contains("tipo de dado incompatível") == true, "\(key.error ?? "")")
    #expect(await engine.counts() == ["r": 2, "s": 1])
}

/// A learner's piece that doesn't compile leaves the lab on the reference and says which one it was.
@Test func brokenStudentPieceFallsBackToTheReference() async throws {
    let engine = PocketEngine(sources: sources)
    let broken = minePieces(.en) { $0.id == "record" ? "export function encodeRecord( {" : $0.solution }
    guard case .compileFailed(let error) = await engine.open(bytes: nil, mine: broken, language: .en) else {
        Issue.record("opened without reporting the broken piece")
        return
    }
    #expect(error.file == "record")
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY)").ok)
}

/// An infinite loop in a learner's piece is interrupted, and the file goes back to what it was. The
/// loop spares page 1, because CREATE TABLE also goes through insertRow to write to sqlite_schema.
@Test func infiniteLoopInAPieceIsStoppedAndRolledBack() async throws {
    let engine = PocketEngine(sources: sources, timeLimit: 2)
    let looping = minePieces(.en) {
        $0.id == "insert" ? $0.solution.replacingOccurrences(of: "function insertRow(", with: "function insertRow(pager: any, root: number, ...a: any[]): any { if (root !== 1) while (true) {} return unusedInsertRow(pager, root, ...a); }\nfunction unusedInsertRow(") : $0.solution
    }
    #expect(await engine.open(bytes: nil, mine: looping, language: .en) == .opened)
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY)").ok)
    let before = await engine.bytes()
    #expect(await engine.exec("INSERT INTO t VALUES (1)", language: .en) == .timeout)
    #expect(await engine.bytes() == before)
    #expect(try await run(engine, "SELECT * FROM t").total == 0)
}

/// The Stop button: the statement ends halfway, the file stays as it was, and the next one runs.
@Test func stoppingACommandLeavesTheFileAsItWas() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    _ = try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)")
    _ = try await run(engine, ".fill t 200")
    let before = await engine.bytes()
    let stop = StopSignal()
    async let outcome = engine.exec(".fill t 100.000", language: .pt, stop: stop)
    try await Task.sleep(for: .milliseconds(500))
    let asked = ContinuousClock.now
    stop.set()
    #expect(await outcome == .stopped)
    #expect(ContinuousClock.now - asked < .seconds(5))
    #expect(await engine.bytes() == before)
    #expect(await engine.exec("SELECT * FROM t", language: .pt, stop: stop) == .stopped, "stopped before starting")
    #expect(try await run(engine, "SELECT * FROM t").total == 200)
    #expect(try await run(engine, ".fill t 20").ok)
}

/// Sliced up to listen for Stop, the deadline still applies.
@Test func aStoppableCommandStillHasATimeLimit() async throws {
    let engine = PocketEngine(sources: sources, timeLimit: 1)
    let looping = minePieces(.en) {
        $0.id == "insert" ? $0.solution.replacingOccurrences(of: "function insertRow(", with: "function insertRow(pager: any, root: number, ...a: any[]): any { if (root !== 1) while (true) {} return unusedInsertRow(pager, root, ...a); }\nfunction unusedInsertRow(") : $0.solution
    }
    #expect(await engine.open(bytes: nil, mine: looping, language: .en) == .opened)
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY)").ok)
    #expect(await engine.exec("INSERT INTO t VALUES (1)", language: .en, stop: StopSignal()) == .timeout)
}

/// A statement that changes the row needs all of it: no index covers it. The plans are those of sqlite3.
@Test func updateAndDeleteNeverUseACoveringIndex() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .en)
    let setup = ["CREATE TABLE t (id INTEGER PRIMARY KEY, n INTEGER) STRICT", "CREATE INDEX t_n ON t(n)"]
    for sql in setup { _ = try await run(engine, sql) }
    _ = try await run(engine, ".fill t 50")
    for sql in ["UPDATE t SET n = 1", "UPDATE t SET n = 2 WHERE n = 1", "DELETE FROM t WHERE n > 5", "DELETE FROM t WHERE n + 1 = 4"] {
        let plan = try #require(try await run(engine, sql).plan)
        #expect(!plan[0].contains("COVERING"), "\(sql)")
        #expect(try sqlite3("\(setup.joined(separator: ";")); EXPLAIN QUERY PLAN \(sql);").contains("`--\(plan[0])"), "\(sql): \(plan)")
    }
    // sqlite3 empties the table without reading the rows and shows no plan; here the database reads them.
    #expect(try await run(engine, "DELETE FROM t").plan == ["SCAN t"])
}

@Test func countsCarryTheThousandsSeparator() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    _ = try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, n INTEGER, a TEXT)")
    #expect(try await run(engine, ".fill t 1.500", language: .pt).message == "1.500 linhas inseridas.")
    #expect(try await run(engine, ".fill t 1,000;", language: .en).message == "1,000 rows inserted.")
    #expect(try await run(engine, ".fill t 1,500", language: .pt).error != nil)
    #expect(try await run(engine, "ALTER TABLE t DROP COLUMN n", language: .pt).message == "Coluna n removida: 2.500 linhas regravadas.")
    #expect(try await run(engine, "DELETE FROM t WHERE id > 1").ok)
    #expect(try await run(engine, "ALTER TABLE t ADD COLUMN b INTEGER").ok)
    #expect(try await run(engine, "ALTER TABLE t DROP COLUMN a", language: .en).message == "Column a dropped: 1 row rewritten.")
}

@Test func sqliteCheckReadsItsOutput() {
    let report = SQLiteCheck.parse("version\t3.51.0\nok\ncount\tt\t12\ncount\tu\t0\n")
    #expect(report.version == "3.51.0")
    #expect(report.isOK)
    #expect(report.counts == ["t": 12, "u": 0])
    let broken = SQLiteCheck.parse("version\t3.51.0\n*** in database main ***\nPage 3: btreeInitPage() returns error code 11\ncount\tt\t2\n")
    #expect(!broken.isOK)
    #expect(broken.integrity.count == 2)
}

@Test func aNegativeLimitIsNoLimit() async throws {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .pt)
    _ = try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)")
    #expect(try await run(engine, ".fill t 1500", language: .pt).message == "1.500 linhas inseridas.")
    #expect(try await run(engine, ".fill t 1000", language: .en).message == "1,000 rows inserted.")
    #expect(try await run(engine, ".fill t 1", language: .pt).message == "1 linha inserida.")
    #expect(try await run(engine, "SELECT * FROM t LIMIT -1").total == 2501)
    #expect(try await run(engine, "SELECT * FROM t LIMIT 0").total == 0)
    #expect(try await run(engine, "SELECT * FROM t LIMIT 3").total == 3)
}

/// Measured with the machine busy: 34 seconds on the largest `.fill`, and 67 on the ALTER that
/// rewrites its 676 pages.
@Test func theTimeLimitGrowsWithTheWork() {
    #expect(PocketEngine.extraTime(for: ".fill s 100000", pages: 2) == 100)
    #expect(PocketEngine.extraTime(for: ".fill s 100.000", pages: 2) == 100)
    #expect(PocketEngine.extraTime(for: "alter TABLE s DROP COLUMN n", pages: 676) == 169)
    #expect(PocketEngine.extraTime(for: "UPDATE s SET n = 1", pages: 1_000_000) == 240)
    #expect(PocketEngine.extraTime(for: "SELECT * FROM s", pages: 676) == 0)
}
