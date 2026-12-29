import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// O que as figuras sobre o custo de uma página afirmam, medido no `sqlite3` e nas peças de referência.

@Test(arguments: PageSizeCost.all)
func pageSizeFigureIsWhatSQLiteWrites(cost: PageSizeCost) throws {
    let output = try sqlite3("""
    PRAGMA page_size = \(cost.id);
    CREATE TABLE s (id INTEGER PRIMARY KEY, t TEXT, g INT);
    WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM c WHERE i < \(PageSizeCost.rows))
      INSERT INTO s SELECT i, printf('%.*c', 85, 'x'), i % 1000 FROM c;
    SELECT (SELECT max(length(path) - length(replace(path, '/', ''))) FROM dbstat WHERE name = 's') || ' '
      || (SELECT CAST(round(avg(ncell)) AS INT) FROM dbstat WHERE name = 's' AND pagetype = 'leaf') || ' '
      || (SELECT page_count * page_size FROM pragma_page_count, pragma_page_size);
    """)
    let numbers = output.split(separator: " ").compactMap { Int($0) }
    try #require(numbers.count == 3, "\(output)")
    #expect(numbers[0] == cost.levels)
    #expect(numbers[1] == cost.rowsPerLeaf)
    #expect(numbers[2] == cost.fileBytes)
}

/// A folha depois de cada passo, com os bytes que o SQLite gravou.
@Test func slottedPageFigureIsWhatSQLiteWrites() throws {
    for (step, page) in PageLife.pages(.sqlite).enumerated() {
        let changes = PageLife.story.prefix(step + 1).map(\.sql).joined(separator: "; ")
        let hex = try sqlite3("""
        PRAGMA secure_delete = 0;
        CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT);
        \(changes);
        SELECT hex(data) FROM sqlite_dbpage WHERE pgno <= 2 ORDER BY pgno;
        """).split(separator: "\n").suffix(2).map { line in
            stride(from: 0, to: line.count, by: 2).map { i in
                Int(line.dropFirst(i).prefix(2), radix: 16)!
            }
        }
        // O `sqlite3` da Apple guarda alguns bytes no fim de cada página, e tudo começa antes.
        let reserved = hex[0][20], leaf = hex[1]
        func number(_ at: Int) -> Int { leaf[at] * 256 + leaf[at + 1] }
        #expect((0..<number(3)).map { number(8 + 2 * $0) + reserved } == page.cells.map(\.offset), "passo \(step)")
        #expect(number(5) + reserved == page.contentStart)
        #expect(leaf[7] == page.fragmentBytes)
        var holes: [PageLife.Hole] = [], at = number(1)
        while at > 0 {
            holes.append(PageLife.Hole(offset: at + reserved, size: number(at + 2)))
            at = number(at)
        }
        #expect(holes == page.holes)
        #expect(page.movedBytes == 0)
    }
}

@Test func slottedPageFigureIsWhatThePocketDatabaseWrites() async throws {
    let engine = PocketEngine(sources: sources)
    try #require(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    _ = await engine.exec("CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT)", language: .en)
    for (change, figure) in zip(PageLife.story, PageLife.pages(.pocket)) {
        _ = await engine.exec(change.sql, language: .en)
        let page = try #require(await engine.page(2))
        #expect(page.cells.map(\.offset) == figure.cells.map(\.offset))
        #expect(page.cells.map(\.text) == figure.cells.map { "\($0.id): NULL, \"\($0.name)\"" })
        #expect(page.contentStart == figure.contentStart)
    }
    #expect(PageLife.pages(.pocket).last?.movedBytes == 50)
}

@Test func recordBuilderFigureIsTheEncodedRecord() async throws {
    func literal(_ value: BuiltRecord.Value) -> String {
        switch value {
        case .null: "null"
        case .int(let n): "\(n)"
        case .real(let x): "\(x)"
        case .text(let text): "'\(text)'"
        }
    }
    let records = BuiltRecord.points.flatMap { points in
        [0, 3, 57, 58, BuiltRecord.longestName].map { BuiltRecord(points: points, nameLength: $0, active: $0 != 3) }
    }
    let rows = records.map { "[" + $0.values.map(literal).joined(separator: ", ") + "]" }.joined(separator: ", ")
    let written = try await runPieces("return [\(rows)].map(row => Array.from(encodeRecord(row)));", as: [[Int]].self)
    #expect(written == records.map { $0.bytes.map(Int.init) })
    #expect(records.map { $0.types[2].count }.prefix(5) == [1, 1, 1, 2, 2])
}

/// As contas da leitura: 39 linhas numa folha têm 78 bytes de ponteiros, e o arquivo de um milhão de linhas, 24.388 páginas.
@Test func theReadingCountsPagesRight() {
    let cost = PageSizeCost.all[2]
    #expect(cost.fileBytes / cost.id == 24_388)
    #expect(100_000_000 / cost.id / 1000 == 24)
}
