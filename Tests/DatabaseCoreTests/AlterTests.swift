import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// ALTER TABLE in the pocket database: sqlite3 reads the file after each form, with the same rows,
/// old rows read the DEFAULT, and a refusal doesn't change the file.

private func run(_ engine: PocketEngine, _ sql: String, language: AppLanguage = .en) async throws -> CommandResult {
    switch await engine.exec(sql, language: language) {
    case .result(let result): return result
    case let other: throw Failure.unexpected("\(sql): \(other)")
    }
}

private enum Failure: Error { case unexpected(String) }

private func opened(mine: [MinePiece] = [], language: AppLanguage = .en) async -> PocketEngine {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: mine, language: language)
    return engine
}

/// The script of the four forms, on a table with an index and several leaves.
private let script = [
    "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
    ".fill customer 400",
    "CREATE INDEX customer_name ON customer(name)",
    "ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0",
    "INSERT INTO customer VALUES (1000, 'new customer', 10.5, 1)",
    "INSERT INTO customer (id, name) VALUES (1001, 'no vip given')",
    "ALTER TABLE customer RENAME COLUMN name TO full_name",
    "ALTER TABLE customer RENAME TO client",
    "ALTER TABLE client DROP COLUMN balance",
    "CREATE INDEX client_vip ON client(vip)",
]

@Test func alterKeepsTheFileValidForSQLite() async throws {
    let engine = await opened()
    for sql in script {
        let result = try await run(engine, sql)
        #expect(result.ok, "\(sql): \(result.error ?? "")")
    }
    let dropped = try await run(engine, "ALTER TABLE client DROP COLUMN full_name")
    #expect(dropped.error?.contains("error in index customer_name after drop column") == true, "\(dropped.error ?? "")")
    #expect(dropped.error?.hasSuffix("no DROP INDEX") == true)

    let overview = try #require(await engine.overview())
    #expect(overview.schema.map(\.name) == ["client", "customer_name", "client_vip"])
    #expect(overview.schema.first?.sql == "CREATE TABLE \"client\"(id INTEGER PRIMARY KEY, full_name TEXT, vip INTEGER DEFAULT 0)")

    let query = "SELECT id, full_name, vip FROM client WHERE id > 390 ORDER BY id"
    let ours = try await run(engine, query)
    #expect(ours.rows?.first?.last == .number(0), "as linhas antigas leem o DEFAULT")
    #expect(ours.rows?.suffix(2).map { $0.last } == [.number(1), .number(0)])
    let bytes = try #require(await engine.bytes())
    let report = try await SQLiteCheck.run(bytes: bytes, tables: ["client"], query: query).get()
    #expect(report.isOK, "\(report.integrity)")
    #expect(report.counts == ["client": 402])
    guard case .rows(let theirs) = report.query else {
        Issue.record("o sqlite3 não rodou a consulta: \(String(describing: report.query))")
        return
    }
    #expect(SQLiteCheck.sameRows(ours.rows ?? [], theirs, ordered: true), "\(ours.rows ?? []) × \(theirs)")
}

/// A refusal comes in the learner's language and leaves the file as it was. The table is STRICT:
/// without that, a DEFAULT of another type would be accepted, as in SQLite.
@Test func refusedAlterChangesNothing() async throws {
    let engine = await opened(language: .pt)
    #expect(try await run(engine, "CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT, b TEXT) STRICT", language: .pt).ok)
    #expect(try await run(engine, "INSERT INTO t VALUES (1, 'um', 'one')", language: .pt).ok)
    let before = await engine.bytes()
    for (sql, words) in [
        ("ALTER TABLE t DROP COLUMN id", "PRIMARY KEY"),
        ("ALTER TABLE t ADD COLUMN c INTEGER DEFAULT 'x'", "DEFAULT"),
        ("ALTER TABLE t RENAME COLUMN a TO b", "coluna repetida"),
        ("ALTER TABLE t RENAME TO t", "já existe"),
        ("CREATE TABLE u (a INTEGER DEFAULT 1)", "ADD COLUMN"),
    ] {
        let result = try await run(engine, sql, language: .pt)
        #expect(!result.ok, "\(sql)")
        #expect(result.error?.contains(words) == true, "\(sql): \(result.error ?? "")")
    }
    #expect(await engine.bytes() == before)
}

/// A UNIQUE in the schema text promises SQLite an index that the pocket database doesn't create,
/// and the file opened as "malformed". The other constraints would be written down without being
/// enforced.
@Test(arguments: ["CREATE TABLE t (a TEXT %)", "ALTER TABLE t ADD COLUMN b TEXT %"])
func constraintsAreRefused(form: String) async throws {
    let engine = await opened(language: .pt)
    if form.hasPrefix("ALTER") {
        #expect(try await run(engine, "CREATE TABLE t (a TEXT)", language: .pt).ok)
        #expect(try await run(engine, "INSERT INTO t VALUES ('um')", language: .pt).ok)
    }
    let before = await engine.bytes()
    for constraint in ["UNIQUE", "unique", "NOT NULL", "COLLATE NOCASE", "REFERENCES u"] {
        let sql = form.replacingOccurrences(of: "%", with: constraint)
        let result = try await run(engine, sql, language: .pt)
        #expect(!result.ok && result.sqlError == true, "\(sql)")
        #expect(result.error?.contains(constraint.uppercased().replacingOccurrences(of: " NOCASE", with: "").replacingOccurrences(of: " U", with: "")) == true,
                "\(sql): \(result.error ?? "")")
    }
    #expect(await engine.bytes() == before)
}

/// A file that sqlite3 created with constraints still opens.
@Test func aFileWithConstraintsStillOpens() async throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("restricoes-\(UUID().uuidString).db")
    defer { try? FileManager.default.removeItem(at: file) }
    let sqlite = Process()
    sqlite.executableURL = URL(filePath: "/usr/bin/sqlite3")
    sqlite.arguments = [file.path, "CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT NOT NULL); INSERT INTO t VALUES (1, 'um')"]
    try sqlite.run()
    sqlite.waitUntilExit()
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: try Data(contentsOf: file), mine: [], language: .en)
    #expect(try await run(engine, "SELECT a FROM t").rows == [[.string("um")]])
}

/// With the solutions as the learner's pieces, the file comes out the same as the reference's, byte for byte.
@Test func studentAlterMakesTheSameFile() async throws {
    let reference = await opened()
    let mine = await opened(mine: allCheckpoints(.pt).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }, language: .pt)
    for sql in script {
        #expect(try await run(reference, sql).ok, "\(sql)")
        #expect(try await run(mine, sql, language: .pt).ok, "\(sql)")
    }
    let a = try #require(await reference.bytes())
    let b = try #require(await mine.bytes())
    #expect(a == b)
}
