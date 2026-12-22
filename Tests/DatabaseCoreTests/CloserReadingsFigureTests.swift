import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// As figuras das leituras da parte 5: os textos do esquema, os bytes e as afinidades que elas
/// mostram são os que o motor de referência dá.

private typealias Figures = CloserReadingsFigures

/// Roda os comandos num arquivo novo e devolve o esquema e o resultado do último.
private func run(_ statements: [String]) async throws -> (schema: [SchemaEntry], last: CommandResult) {
    let engine = PocketEngine(sources: sources)
    _ = await engine.open(bytes: nil, mine: [], language: .en)
    var last: CommandResult?
    for sql in statements {
        guard case .result(let result) = await engine.exec(sql, language: .en) else { throw CocoaError(.featureUnsupported) }
        #expect(result.ok, "\(sql): \(result.error ?? "")")
        last = result
    }
    return (try #require(await engine.overview()).schema, try #require(last))
}

/// Avalia uma expressão com as peças de referência e decodifica o JSON dela.
private func evaluate<T: Decodable & Sendable>(_ expression: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("sql", sources.sql), ("query", sources.query),
                               ("wal", sources.wal), ("closer", sources.closer)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify(\(expression))")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

@Test func renameFigureMatchesTheSchema() async throws {
    let stored = Figures.Rename.stored
    let setup = [Figures.Edit.after(stored.tableText), Figures.Edit.after(stored.indexText)]
    for rename in Figures.Rename.allCases {
        #expect(Figures.Edit.before(rename.tableText) == setup[0])
        #expect(Figures.Edit.before(rename.indexText) == setup[1])
        let schema = try await run(setup + (rename.sql.map { [$0] } ?? [])).schema
        #expect(schema.map(\.sql) == [Figures.Edit.after(rename.tableText), Figures.Edit.after(rename.indexText)])
        #expect(schema.map(\.name) == [Figures.Edit.after(rename.owner), "cust_city"])
        #expect(schema.map(\.root) == [2, 3])
    }
}

@Test func shortRecordFigureShowsTheRealBytes() async throws {
    func hex(_ values: String) async throws -> [String] {
        try await evaluate("Array.from(encodeRecord(\(values)), b => (b < 16 ? '0' : '') + b.toString(16))", as: [String].self)
    }
    #expect(try await hex("[null, 'ana']") == Figures.oldRow)
    #expect(try await hex("[null, 'bia', 1]") == Figures.newRow)
    let read = try await run([
        "CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT) STRICT", "INSERT INTO customer VALUES (1, 'ana')",
        "ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0", "INSERT INTO customer VALUES (2, 'bia', 1)",
        "SELECT id, name, vip FROM customer",
    ]).last
    #expect(read.rows == [[.number(1), .string("ana"), .number(0)], [.number(2), .string("bia"), .number(1)]])
}

@Test func dropAndFormFiguresMatchTheSchema() async throws {
    let dropped = try await run([Figures.Edit.before(Figures.dropped), "ALTER TABLE customer DROP COLUMN city"]).schema
    #expect(dropped.map(\.sql) == [Figures.Edit.after(Figures.dropped)])

    func full(_ text: String) -> String { text.replacing("…", with: "INTEGER PRIMARY KEY") }
    for form in Figures.forms {
        let schema = try await run([full(Figures.Edit.before(form.text)), "ALTER TABLE person \(form.sql)"]).schema
        #expect(schema.map(\.sql) == [full(Figures.Edit.after(form.text))], "\(form.sql)")
    }
}

@Test func affinityFigureDecidesLikeTheEngine() async throws {
    for (index, rule) in Figures.rules.enumerated() {
        for type in rule.examples { #expect(Figures.decide(type).rule == index, "\(type)") }
    }
    let types = Figures.rules.flatMap(\.examples) + Figures.triedTypes
    let list = String(decoding: try JSONEncoder().encode(types), as: UTF8.self)
    let affinities = try await evaluate("\(list).map(t => typeAffinity(t, false))", as: [String].self)
    #expect(affinities == types.map { Figures.rules[Figures.decide($0).rule].affinity })
}
