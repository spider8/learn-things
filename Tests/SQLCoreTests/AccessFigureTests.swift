import Foundation
import Testing
@testable import SQLCore

/// As outras figuras do capítulo 14: os custos, os índices compostos, o bitmap e o BRIN, medidos de novo no servidor.
extension DatabaseTests {
    private typealias Rows = (_ sql: String) async throws -> [[String]]

    /// Roda com os índices criados numa transação que se desfaz.
    private static func with(_ indexes: String..., body: (Rows) async throws -> Void) async throws {
        let c = try grader(fresh: false)
        _ = try await c.exec("DROP INDEX IF EXISTS c14.figura_usuario, c14.figura_tipo, c14.figura_composto, c14.figura_brin")
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c14, public")
        for index in indexes { _ = try await c.exec("CREATE INDEX \(index)") }
        _ = try await c.exec("ANALYZE eventos")
        try await body { sql in try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        _ = try await c.exec("ROLLBACK")
    }

    /// O nó de cima do plano, medido.
    private static func plan(_ rows: Rows, _ condition: String, analyze: Bool = true) async throws -> [String: Any] {
        let json = try await rows("EXPLAIN (\(analyze ? "ANALYZE, " : "")FORMAT JSON) SELECT * FROM eventos WHERE \(condition)")[0][0]
        return try #require(((try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])?.first)?["Plan"] as? [String: Any])
    }

    private static func pages(_ node: [String: Any]) -> Int { (node["Shared Hit Blocks"] as? Int ?? 0) + (node["Shared Read Blocks"] as? Int ?? 0) }

    @Test func theAccessCostsAreTheServers() async throws {
        try await Self.with("figura_usuario ON eventos (usuario_id)") { rows in
            // Amostra do tamanho da tabela: com a de sempre, a estimativa muda a cada rodada.
            _ = try await rows("SET LOCAL default_statistics_target = 1000")
            _ = try await rows("ANALYZE eventos")
            for ssd in [false, true] {
                _ = try await rows("SET LOCAL random_page_cost = \(ssd ? "1.1" : "4")")
                for column in AccessCosts.Column.allCases {
                    let costs = AccessCosts(column, ssd: ssd)
                    for point in costs.points where [0.5, 2, 20, 50, 80].contains(point.share) {
                        let condition = "\(column.rawValue) BETWEEN 1 AND \(Int((point.share / 100 * Double(column.distinct)).rounded()))"
                        for path in AccessCosts.Path.allCases {
                            for (setting, one) in [("seqscan", AccessCosts.Path.seqScan), ("indexscan", .indexScan), ("bitmapscan", .bitmap)] {
                                _ = try await rows("SET LOCAL enable_\(setting) = \(path == one ? "on" : "off")")
                            }
                            let node = try await Self.plan(rows, condition, analyze: false)
                            let found = try #require(node["Total Cost"] as? Double), expected = costs.cost(path, share: point.share)
                            #expect(node["Node Type"] as? String == path.rawValue)
                            // A figura foi medida com a amostra comum, que erra mais nas frações pequenas.
                            #expect(abs(found - expected) <= expected * (point.share < 5 ? 0.12 : 0.05), "\(column) \(path) \(point.share)%: \(found), e a figura diz \(expected)")
                        }
                    }
                }
            }
        }
    }

    @Test(arguments: CompositeIndex.Query.allCases)
    func theCompositeIndexIsReadLikeThat(_ query: CompositeIndex.Query) async throws {
        for reading in CompositeIndex(query).readings {
            try await Self.with("figura_composto ON eventos (\(reading.columns.joined(separator: ", ")))") { rows in
                _ = try await rows("SET LOCAL enable_seqscan = off")
                _ = try await rows("SET LOCAL enable_indexscan = off")
                let heap = try await Self.plan(rows, query.condition)
                let index = try #require((heap["Plans"] as? [[String: Any]])?.first)
                #expect(index["Index Name"] as? String == "figura_composto")
                #expect((index["Actual Rows"] as? NSNumber)?.intValue == reading.kept)
                #expect(index["Index Searches"] as? Int == reading.searches)
                // A primeira leitura de uma conexão passa também pela metapage.
                #expect(abs(Self.pages(index) - reading.pages) <= 3, "\(reading.columns): \(Self.pages(index)) páginas")
            }
        }
    }

    @Test func theBitmapVisitsEachPageOnce() async throws {
        try await Self.with("figura_usuario ON eventos (usuario_id)", "figura_tipo ON eventos (tipo)") { rows in
            _ = try await rows("SET LOCAL enable_seqscan = off")
            let condition = "usuario_id BETWEEN \(HeapVisits.users.lowerBound) AND \(HeapVisits.users.upperBound)"
            let bitmap = try await Self.plan(rows, condition)
            #expect(bitmap["Exact Heap Blocks"] as? Int == HeapVisits.marked.count { $0 > 0 })
            #expect((bitmap["Actual Rows"] as? NSNumber)?.intValue == HeapVisits.rows)
            #expect(HeapVisits.marked.reduce(0, +) == HeapVisits.rows)

            _ = try await rows("SET LOCAL work_mem = '64kB'")
            let short = try await Self.plan(rows, condition)
            #expect(short["Exact Heap Blocks"] as? Int == HeapVisits.exact)
            #expect(short["Lossy Heap Blocks"] as? Int == HeapVisits.lossy)
            #expect((short["Rows Removed by Index Recheck"] as? NSNumber)?.intValue == HeapVisits.recheck)
            #expect(HeapVisits.vague.count == HeapVisits.lossy)

            _ = try await rows("SET LOCAL work_mem = '4MB'")
            let both = try await Self.plan(rows, "tipo = 'erro' AND usuario_id < 2000")
            #expect((both["Plans"] as? [[String: Any]])?.first?["Node Type"] as? String == "BitmapAnd")
            #expect(both["Exact Heap Blocks"] as? Int == HeapVisits.both.count { $0 > 0 })
            #expect((both["Actual Rows"] as? NSNumber)?.intValue == HeapVisits.both.reduce(0, +))
            #expect(HeapVisits.errors.count { $0 > 0 } == 200 && HeapVisits.errors.reduce(0, +) == 1000)
            #expect(HeapVisits.lowUsers.allSatisfy { $0 > 0 } && HeapVisits.lowUsers.reduce(0, +) == 19_990)

            // Uma visita por linha, mais as páginas do índice.
            _ = try await rows("SET LOCAL enable_bitmapscan = off")
            let index = try await Self.plan(rows, condition)
            #expect(index["Node Type"] as? String == "Index Scan")
            #expect((HeapVisits.rows...HeapVisits.rows + 60).contains(Self.pages(index)))
        }
    }

    @Test func theBrinRulesOutTheSameRanges() async throws {
        for (column, asked, condition) in [
            (BrinSummary.Column.created, 59 * 1440..<66 * 1440, "criado_em >= '2025-03-01' AND criado_em < '2025-03-08'"),
            (.created, 90 * 1440..<97 * 1440, "criado_em >= '2025-04-01' AND criado_em < '2025-04-08'"),
            (.user, 4001..<4501, "usuario_id BETWEEN 4001 AND 4500"),
        ] {
            try await Self.with("figura_brin ON eventos USING brin (\(column.rawValue))") { rows in
                _ = try await rows("SET LOCAL enable_seqscan = off")
                let node = try await Self.plan(rows, condition), reading = BrinSummary(column).reading(asked)
                #expect(node["Lossy Heap Blocks"] as? Int == reading.pages)
                #expect((node["Actual Rows"] as? NSNumber)?.intValue == reading.rows)
                #expect((node["Rows Removed by Index Recheck"] as? NSNumber)?.intValue == reading.discarded)
            }
        }
    }
}
