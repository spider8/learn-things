import Foundation
import LearnCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// Os bytes desenhados na leitura `paginas` são os que o motor grava.

private func database(_ commands: [String]) async throws -> PocketEngine {
    let engine = PocketEngine(sources: sources)
    try #require(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    for command in commands {
        guard case .result(let result) = await engine.exec(command, language: .en), result.ok else {
            throw CocoaError(.featureUnsupported, userInfo: [NSDebugDescriptionErrorKey: command])
        }
    }
    return engine
}

@Test func fileHeaderFigureIsARealHeader() async throws {
    let engine = try await database([
        "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)", ".fill customer 600", "DELETE FROM customer WHERE id < 300",
    ])
    #expect(try #require(await engine.bytes()).prefix(100) == Data(FileHeaderSample.bytes))
    let overview = try #require(await engine.overview())
    #expect(FileHeaderSample.fields.dropFirst().map(FileHeaderSample.number)
        == [4096, overview.changeCounter, overview.pageCount, 3, overview.freeCount, overview.schemaCookie, 1])
}

@Test func slottedPageFigureMatchesTheEngine() async throws {
    let engine = try await database(["CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT)"])
    for (index, row) in SlottedPage.inserts.enumerated() {
        _ = await engine.exec("INSERT INTO customer VALUES (\(row.0), '\(row.1)')", language: .en)
        let page = try #require(await engine.page(2))
        let figure = SlottedPage(inserted: index + 1)
        #expect(page.cells.map(\.offset) == figure.pointers.map(\.offset))
        #expect(page.cells.map(\.text) == figure.pointers.map { "\($0.id): NULL, \"\($0.name)\"" })
        #expect(page.contentStart - page.pointersEnd == figure.free)
    }
}

@Test func serialTypesFigureIsARealCell() async throws {
    let values = SerialSample.columns.map(\.value).joined(separator: ", ")
    let engine = try await database([
        "CREATE TABLE t (note TEXT, points INTEGER, balance REAL, active INTEGER, name TEXT)", "INSERT INTO t VALUES (\(values))",
    ])
    let page = try #require(await engine.page(2))
    #expect(Array(page.bytes.suffix(SerialSample.cell.count)) == SerialSample.cell)
    #expect(page.cells.map(\.size) == [SerialSample.cell.count])
}
