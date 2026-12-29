import Foundation
import Testing
@testable import SQLCore

extension DatabaseTests {
    /// As figuras do capítulo 17: o que cada `WHERE` faz com as partições, e as funções de hash refeitas em Swift.
    @Test func thePartitionsAreTheServers() async throws {
        let c = try Self.grader(fresh: false)
        let found = try await c.exec("SELECT count(*), pg_relation_size(tableoid) / 8192 FROM c17.eventos GROUP BY tableoid ORDER BY tableoid::regclass::text").rows
        #expect(found.map { $0.map { Int($0 ?? "") } } == zip(EventPartitions.rows, EventPartitions.pages).map { [$0, $1] })
    }

    @Test(arguments: EventPartitions.prunings) func thePartitionDropsOutWhenTheFigureSays(_ item: EventPartitions.Pruning) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c17, public; SET LOCAL timezone = 'America/Sao_Paulo'; DEALLOCATE ALL")
        if let setup = item.setup { _ = try await c.exec(setup) }
        let text = try await c.exec("EXPLAIN (ANALYZE, FORMAT JSON) \(item.query)").rows[0][0] ?? ""
        _ = try await c.exec("DEALLOCATE ALL; ROLLBACK")
        let root = try #require((try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]])?.first?["Plan"] as? [String: Any])

        var removed: Int?, scans: [(month: Int, loops: Double)] = []
        func walk(_ node: [String: Any]) {
            if let count = node["Subplans Removed"] as? Int { removed = count }
            if let table = node["Relation Name"] as? String, table.hasPrefix("eventos_2025_") {
                scans.append((Int(table.suffix(2))! - 1, node["Actual Loops"] as? Double ?? 0))
            }
            (node["Plans"] as? [[String: Any]] ?? []).forEach(walk)
        }
        walk(root)
        #expect(Set(scans.filter { $0.loops > 0 }.map(\.month)) == item.kept)
        switch item.known {
        case .planning: #expect(removed == nil && scans.count == item.kept.count)
        case .startup: #expect(removed == 12 - item.kept.count && scans.count == item.kept.count)
        case .execution, nil: #expect((removed ?? 0) == 0 && scans.count == 12)
        }
        #expect((root["Shared Hit Blocks"] as? Int ?? 0) + (root["Shared Read Blocks"] as? Int ?? 0) == item.pages)
    }

    @Test func theRetentionIsMeasured() async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c17, public; CREATE TABLE eventos_plana AS SELECT * FROM eventos; CREATE TEMP TABLE marca AS SELECT pg_current_wal_insert_lsn() AS lsn")
        func wal() async throws -> Double { Double(try await c.exec("SELECT pg_wal_lsn_diff(pg_current_wal_insert_lsn(), lsn) FROM marca").rows[0][0] ?? "")! }
        let sheet = try await c.exec("SELECT max((ctid::text::point)[0])::int + 1 FROM eventos_plana WHERE criado_em < '2025-02-01'").rows[0][0]
        #expect(sheet == "\(MonthRetention.januaryPages)")
        _ = try await c.exec("DELETE FROM eventos_plana WHERE criado_em < '2025-02-01'")
        let deleted = try await wal(), said = Double(MonthRetention.deleteWAL(rows: EventPartitions.rows[0]))
        #expect(abs(deleted - said) / said < 0.05)
        _ = try await c.exec("UPDATE marca SET lsn = pg_current_wal_insert_lsn(); ALTER TABLE eventos DETACH PARTITION eventos_2025_01; DROP TABLE eventos_2025_01")
        #expect(try await wal() <= Double(MonthRetention.dropWAL) * 1.5)
        _ = try await c.exec("ROLLBACK")
    }

    @Test func theHashesAreTheServers() async throws {
        let c = try Self.grader(fresh: false)
        let texts = ["x", "0#1", "4#256", "abcdefghijk", "abcdefghijkl", "abcdefghijklmnopq", ""]
        let found = try await c.exec("SELECT hashtext(t) FROM unnest(ARRAY[\(texts.map { "'\($0)'" }.joined(separator: ","))]) WITH ORDINALITY u(t, n) ORDER BY n").rows
        #expect(found.map { $0[0] ?? "" } == texts.map { "\(PostgresHash.text($0))" })
        let shards = try await c.exec("SELECT (hashint4(g)::bigint & 2147483647) % 5 FROM generate_series(1, 300) g ORDER BY g").rows
        #expect(shards.map { $0[0] ?? "" } == (1...300).map { "\(PostgresHash.shard($0, of: 5))" })
    }

    @Test(arguments: [1, 4, 64, 256]) func theRingIsTheServers(_ spots: Int) async throws {
        let c = try Self.grader(fresh: false)
        let row = try await c.exec("""
            WITH anel AS MATERIALIZED (SELECT n AS shard, hashtext(n || '#' || v) AS h FROM generate_series(0, 4) n, generate_series(1, \(spots)) v),
            chaves AS (SELECT hashtext(g::text) AS h FROM generate_series(1, \(Rebalance.keys)) g),
            dono AS (
              SELECT coalesce((SELECT shard FROM anel a WHERE a.shard < 4 AND a.h >= c.h ORDER BY a.h LIMIT 1), (SELECT shard FROM anel a WHERE a.shard < 4 ORDER BY a.h LIMIT 1)) AS antes,
                     coalesce((SELECT shard FROM anel a WHERE a.h >= c.h ORDER BY a.h LIMIT 1), (SELECT shard FROM anel a ORDER BY a.h LIMIT 1)) AS depois
              FROM chaves c)
            SELECT count(*) FILTER (WHERE antes <> depois), count(*) FILTER (WHERE antes = 0), count(*) FILTER (WHERE depois = 0), count(*) FILTER (WHERE depois = 4), count(*) FILTER (WHERE antes <> depois AND depois <> 4) FROM dono
            """).rows[0].map { Double($0 ?? "")! / Double(Rebalance.keys) }
        let ring = Rebalance(.ring(spots))
        #expect(row == [ring.moved, ring.before[0], ring.after[0], ring.after[4], 0])
    }

    @Test(arguments: ShardLoad.Routing.allCases, ShardLoad.Workload.allCases) func theShardsCarryWhatTheFigureSays(_ routing: ShardLoad.Routing, _ workload: ShardLoad.Workload) async throws {
        let c = try Self.grader(fresh: false)
        let shard = routing == .hash ? "(hashint4(g)::bigint & 2147483647) % 4" : "(g - 1) / \(workload.keys / 4)"
        let rows = switch workload {
        case .equal: "1"
        case .giant: "CASE WHEN g = 7 THEN 200000 WHEN g % 100 = 0 THEN 5000 ELSE 50 END"
        case .newest: "CASE WHEN date '2025-01-01' + (g / 274) >= '2025-12-01' THEN 1 ELSE 0 END"
        }
        let found = try await c.exec("SELECT sum(\(rows)) FROM generate_series(1, \(workload.keys)) g GROUP BY \(shard) ORDER BY \(shard)").rows
        #expect(found.map { Int($0[0] ?? "") } == ShardLoad(routing, workload).loads)
    }
}
