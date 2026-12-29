import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

/// O ALTER TABLE no Banco de bolso: o sqlite3 lê o arquivo depois de cada forma, com as mesmas
/// linhas, as linhas antigas leem o DEFAULT, e uma recusa não muda o arquivo.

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

/// O roteiro das quatro formas, numa tabela com índice e várias folhas.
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

/// Uma recusa vem no idioma do aluno e deixa o arquivo como estava. A tabela é STRICT: sem ela, o
/// DEFAULT de outro tipo seria aceito, como no SQLite.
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

/// Um UNIQUE no texto do esquema promete ao SQLite um índice que o banco de bolso não cria, e o
/// arquivo abria como "malformed". As outras restrições ficariam escritas sem valer.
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

/// Um arquivo que o sqlite3 criou com restrições continua abrindo.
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

/// Com as soluções como peças do aluno, o arquivo sai igual ao da referência, byte a byte.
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
