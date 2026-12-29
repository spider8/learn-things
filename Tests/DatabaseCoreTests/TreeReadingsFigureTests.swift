import Foundation
import LearnCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// O que as figuras das leituras da parte 2 calculam, conferido no motor.

private typealias Figures = TreeReadingsFigures

private func opened(_ statements: [String]) async throws -> PocketEngine {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    for sql in statements {
        guard case .result(let result) = await engine.exec(sql, language: .en) else {
            Issue.record("\(sql)")
            continue
        }
        #expect(result.ok, "\(sql)")
    }
    return engine
}

private func root(_ name: String, _ engine: PocketEngine) async throws -> Int {
    try #require(await engine.overview()?.schema.first { $0.name == name }).root
}

@MainActor
@Test func theFigurePathIsTheOneTheEngineReads() async throws {
    let engine = try await opened(["CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)", ".fill customer 600"])
    let tree = try #require(await engine.tree(try await root("customer", engine)))
    let inner = tree.levels.dropLast().joined()
    #expect(!inner.isEmpty && inner.allSatisfy { !$0.elided })
    let interiors = Dictionary(uniqueKeysWithValues: inner.map { ($0.page, Figures.Interior(keys: $0.keys.compactMap { Int($0) }, children: $0.children.map(\.page))) })
    let treePages = Set(tree.levels.joined().map(\.page))
    let edges = interiors.values.flatMap(\.keys).flatMap { [$0, $0 + 1] }
    for rowid in [1, 600] + edges {
        guard case .result(let found) = await engine.exec("SELECT * FROM customer WHERE id = \(rowid)", language: .en) else {
            Issue.record("\(rowid)")
            continue
        }
        #expect(found.total == 1)
        // Achada a linha, o cursor ainda dá um passo, que na ponta de uma folha lê a seguinte: a descida é o começo.
        var read: [Int] = []
        for page in found.events.compactMap(\.page) where treePages.contains(page) && !read.contains(page) { read.append(page) }
        let path = Figures.path(to: rowid, from: tree.page, in: interiors)
        #expect(Array(read.prefix(path.count)) == path, "rowid \(rowid)")
    }
}

@MainActor
@Test func theFigureTreeKeepsItsKeysInOrder() {
    #expect(Figures.path(to: 5000, from: Figures.tableRoot, in: Figures.interiors) == [2, 4, 9])
    // Toda folha vem depois da anterior quando o rowid cresce, e todas são alcançadas.
    let leaves = stride(from: 100, through: 10_000, by: 100).map { Figures.path(to: $0, from: Figures.tableRoot, in: Figures.interiors).last! }
    #expect(leaves == leaves.sorted())
    #expect(Set(leaves) == Set(6...13))
}

@Test func theReachFigureCountsPages() {
    let million = TreeReach(rows: 1_000_000, rowBytes: 100)
    #expect(million.perLeaf == 40)
    #expect(million.levels == [1, 63, 25_000])
    #expect(million.cached == 2)
    #expect(TreeReach(rows: 1000, rowBytes: 100).levels == [1, 25])
    #expect(TreeReach(rows: 10_000_000_000, rowBytes: 100).levels == [1, 4, 1563, 625_000, 250_000_000])
}

@MainActor
@Test func theFigureIndexIsInTheEngineOrder() async throws {
    for entries in [Figures.entries, Figures.indexPages.flatMap(\.entries)] {
        let rows = entries.sorted { $0.rowid < $1.rowid }.map { "INSERT INTO customer VALUES (\($0.rowid), \($0.value))" }
        let engine = try await opened(["CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT)"] + rows + ["CREATE INDEX customer_name ON customer (name)"])
        let tree = try #require(await engine.tree(try await root("customer_name", engine)))
        #expect(tree.keys == entries.map { $0.value.replacing("'", with: "\"") })
        // O rótulo do motor só traz o nome; a ordem dos rowids de um nome repetido sai de uma busca pelo índice.
        guard case .result(let found) = await engine.exec("SELECT id FROM customer WHERE name = 'ana'", language: .en) else {
            Issue.record("SELECT")
            continue
        }
        #expect(found.plan?.contains { $0.contains("customer_name") } == true)
        #expect(found.rows?.map { $0.first?.int } == entries.filter { $0.name == "ana" }.map(\.rowid))
    }
}
