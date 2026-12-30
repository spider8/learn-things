import Foundation
import Testing
@testable import SQLCore

struct LastPiecesTests {
    @Test func theLeafDecidesTheBill() {
        func end(_ engine: RowPlacement.Engine, _ task: RowPlacement.Task) -> [Int] {
            let p = RowPlacement(engine, task), last = p.hops.count - 1
            return [p.descents(through: last), p.visits(through: last), p.newEntries(through: last)]
        }
        #expect(end(.heap, .key) == [1, 1, 0] && end(.clustered, .key) == [1, 0, 0])
        #expect(end(.heap, .email) == [1, 1, 0] && end(.clustered, .email) == [2, 0, 0])
        #expect(end(.heap, .range) == [1, 3, 0] && end(.clustered, .range) == [1, 0, 0])
        #expect(end(.heap, .update)[2] == 2 && end(.clustered, .update)[2] == 0)
    }

    @Test func littleMemoryPaysInPasses() {
        for memory in [SortRuns.Memory.all, .some, .little] { #expect(SortRuns(memory).stages.last == [Array(1...24)]) }
        #expect(SortRuns(.some).stages.map(\.count) == [1, 3, 1])
        #expect(SortRuns(.little).stages.map(\.count) == [1, 8, 3, 1])
        #expect([SortRuns.Memory.all, .some, .little].map { let s = SortRuns($0); return s.writes(through: s.stages.count - 1) } == [0, 1, 2])
        #expect(SortRuns(.topN).stages.last == [[24, 23, 22]])
    }

    @Test func theCallInsideTakesThePool() {
        #expect(PoolLoad(size: 33, arrivals: 1000, inside: false).capacity == 6600)
        #expect(PoolLoad(size: 33, arrivals: 1000, inside: true).capacity == 165)
        #expect(PoolLoad(size: 100, arrivals: 1000, inside: false).capacity == 6600)
        let stuck = PoolLoad(size: 100, arrivals: 1000, inside: true)
        #expect(stuck.capacity == 500 && stuck.busy == 100 && stuck.working == 3 && stuck.backlog == 500)
        #expect(PoolLoad(size: 10, arrivals: 1000, inside: false).busy == 5)
        // A frase diz a conta sem arredondar, e o desenho tem quadrados inteiros.
        let few = [100, 500, 1_000, 5_000].map { PoolLoad(size: 33, arrivals: $0, inside: false) }
        #expect(few.map(\.needed) == [0.5, 2.5, 5, 25] && few.map(\.busy) == [1, 3, 5, 25])
    }

    @Test func aCommitIsOnePointer() {
        let life = SnapshotTable(.life).moments
        #expect(life[1].rows(in: life[1].current) == Array(1...6))
        #expect(life[4].rows(in: 4) == [1, 3, 4, 6, 7, 8])
        // O passado continua legível até a lista dele expirar.
        #expect(life[4].rows(in: 1) == Array(1...6))
        #expect(life[5].orphans == ["b"] && life[6].orphans.isEmpty)
        #expect(life[6].rows(in: 4) == life[4].rows(in: 4))
        let race = SnapshotTable(.race).moments
        #expect(race.last!.rows(in: race.last!.current) == Array(1...9))
        // Um arquivo nunca muda depois de escrito.
        for moments in [life, race] {
            for (a, b) in zip(moments, moments.dropFirst()) { #expect(Set(b.files.filter { f in a.files.contains { $0.name == f.name } }).isSubset(of: a.files)) }
        }
    }
}

extension DatabaseTests {
    @Test func theHeapMovesTheRowAndBothIndexesHear() async throws {
        let s = try await Sessions([], setup: """
            CREATE TABLE org (id int PRIMARY KEY, email text UNIQUE, resto text); ALTER TABLE org ALTER resto SET STORAGE PLAIN;
            INSERT INTO org VALUES \(RowPlacement.rows.map { "(\($0.id), '\($0.name)', repeat('.', 2400))" }.joined(separator: ", "))
            """)
        func slots() async throws -> [Int: String] { Dictionary(uniqueKeysWithValues: try await s.watcher.exec("SELECT id, ctid FROM org").rows.map { (Int($0[0]!)!, $0[1]!) }) }
        #expect(try await slots() == Dictionary(uniqueKeysWithValues: RowPlacement.rows.map { ($0.id, RowPlacement.slot(of: $0.id).description) }))
        _ = try await s.watcher.exec("UPDATE org SET resto = resto || '' WHERE id = \(RowPlacement.asked)")
        #expect(try await slots()[RowPlacement.asked] == RowPlacement.moved.description)
        #expect(try await s.watcher.exec("SELECT pg_stat_get_xact_tuples_hot_updated('org'::regclass)").rows[0][0] == "0")
        try await s.close()
    }

    @Test(arguments: [SortRuns.Memory.all, .some, .little, .topN])
    func theSortWritesWhatTheFigureSays(memory: SortRuns.Memory) async throws {
        let c = try Self.grader(fresh: true), measure = SortRuns(memory).measure
        _ = try await c.exec("SET search_path = c24, public; SET max_parallel_workers_per_gather = 0; SET jit = off; SET work_mem = '\(measure.workMem)'")
        let plan = try await c.exec("EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF) SELECT * FROM ped ORDER BY valor\(memory == .topN ? " LIMIT 10" : "")").rows.map { $0[0]! }.joined(separator: "\n")
        #expect(plan.contains(memory == .all ? "quicksort" : memory == .topN ? "top-N heapsort" : "external merge"))
        let written = plan.firstMatch(of: /written=(\d+)/).map { Int($0.1)! } ?? 0
        #expect(abs(written - measure.written) <= measure.written / 50, "\(plan)")
    }

    /// Com um quinto das linhas, a conta tem de dar o tamanho que o servidor mostra.
    @Test func thePauseLetsTheSpaceComeBack() async throws {
        let s = try await Sessions([], setup: """
            CREATE TABLE u (id int PRIMARY KEY, nome_completo text, email text, nome text) WITH (autovacuum_enabled = off);
            INSERT INTO u SELECT n, 'Pessoa ' || n, 'pessoa' || n || '@ex.com' FROM generate_series(1, 200000) n;
            CREATE TABLE v (LIKE u INCLUDING ALL) WITH (autovacuum_enabled = off); INSERT INTO v TABLE u
            """)
        func pages(_ table: String) async throws -> Double { Double(try await s.watcher.exec("SELECT pg_relation_size('\(table)') / 8192").rows[0][0]!)! }
        let before = try await pages("u")
        _ = try await s.watcher.exec("UPDATE u SET nome = nome_completo")
        let written = try await pages("u") - before
        _ = try await s.watcher.exec("VACUUM v")
        for i in 0..<BackfillSpace.batches {
            let size = 200_000 / BackfillSpace.batches
            _ = try await s.watcher.exec("UPDATE v SET nome = nome_completo WHERE id > \(i * size) AND id <= \((i + 1) * size)")
            _ = try await s.watcher.exec("VACUUM v")
        }
        let end = BackfillSpace(.vacuumed, before: before, written: written).moments.last!.pages
        #expect(abs(try await pages("v") - end) < end / 50)
        #expect(abs(BackfillSpace.before / before - 5) < 0.1 && abs(BackfillSpace.written / written - 5) < 0.15)
        try await s.close()
    }

    @Test func midnightsFollowTheZone() async throws {
        let c = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        for zone in Midnights.Zone.allCases {
            _ = try await c.exec("SET TimeZone = '\(zone.rawValue)'")
            for start in [Midnights.order, 0, 1439] {
                for minutes in [1, 130, 1440, 2000, 3000] {
                    let m = Midnights(start: start, minutes: minutes, zone: zone)
                    let a = "timestamptz '2025-11-08 00:00Z' + interval '\(start) min'", b = "timestamptz '2025-11-08 00:00Z' + interval '\(m.end) min'"
                    let row = try await c.exec("SELECT (\(b))::date - (\(a))::date, (\(b)) - (\(a)), to_char(\(b), 'FMDD HH24:MI')").rows[0]
                    #expect(row == ["\(m.crossed)", m.interval, "\(m.wall(m.end).day) \(m.wall(m.end).clock)"])
                }
            }
        }
    }

    @Test func everyRungOfTheLadder() async throws {
        let s = try await Sessions([], setup: "CREATE TABLE produtos (id int, preco int, estoque int)")
        for top in CheckLadder.Option.allCases {
            for bottom in CheckLadder.Option.allCases {
                func option(_ o: CheckLadder.Option) -> String { o == .none ? "" : "WITH \(o.rawValue) CHECK OPTION" }
                _ = try await s.watcher.exec("""
                    DROP VIEW IF EXISTS cima, baixo; CREATE VIEW baixo AS SELECT * FROM produtos WHERE preco > 100 \(option(bottom));
                    CREATE VIEW cima AS SELECT * FROM baixo WHERE estoque > 0 \(option(top))
                    """)
                for price in [50, 150] {
                    for stock in [0, 5] {
                        let ladder = CheckLadder(top: top, bottom: bottom, price: price, stock: stock)
                        _ = try await s.watcher.exec("TRUNCATE produtos; INSERT INTO produtos VALUES (1, 200, 9)")
                        var refused: String?
                        do { _ = try await s.watcher.exec("UPDATE cima SET preco = \(price), estoque = \(stock)") } catch { refused = "\(error)" }
                        #expect((refused == nil) == ladder.written, "\(top) \(bottom) \(price) \(stock)")
                        if let by = ladder.refusedBy { #expect(refused?.contains(by == .top ? "cima" : "baixo") == true, "\(refused ?? "")") }
                        #expect(try await s.watcher.exec("SELECT count(*) FROM cima").rows[0][0] == (ladder.written ? (ladder.visible ? "1" : "0") : "1"))
                    }
                }
            }
        }
        _ = try await s.watcher.exec("DROP VIEW cima, baixo")
        try await s.close()
    }

    @Test func theFilterHasTheBitsOfTheChapter() async throws {
        let c = try Self.grader(fresh: true)
        _ = try await c.exec("SET search_path = c23, public")
        let bits = try await c.exec("SELECT bloom::text FROM lsm_manifesto WHERE sst = 'sstable_2'").rows[0][0]!
        #expect(Set(bits.enumerated().filter { $0.element == "1" }.map(\.offset)) == BloomBits().lit)
        for key in BloomBits.asked {
            let row = try await c.exec("SELECT lsm_bloom_pos('\(key)')::text, lsm_bloom_talvez(bloom, '\(key)') FROM lsm_manifesto WHERE sst = 'sstable_2'").rows[0]
            #expect(row[0] == "{\(BloomBits.positions(key).map(String.init).joined(separator: ","))}")
            #expect((row[1] == "t") == BloomBits().maybe(key))
        }
        #expect(BloomBits.asked.map(BloomBits().maybe) == [true, false, false, true])
    }
}
