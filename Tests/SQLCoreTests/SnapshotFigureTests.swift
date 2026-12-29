import Foundation
import Testing
@testable import SQLCore

/// O snapshot nunca encontra duas versões da mesma linha, em nenhuma posição da figura.
@Test func aSnapshotFindsOneVersion() {
    for next in 11...13 {
        for eleven in RowHistory.Fate.allCases {
            for twelve in RowHistory.Fate.allCases {
                let history = RowHistory(next: next, eleven: eleven, twelve: twelve)
                #expect(history.versions.filter { history.verdict($0).visible }.count == 1, "\(history)")
            }
        }
    }
}

extension DatabaseTests {
    /// Cada posição da figura encenada com três sessões: o snapshot que o servidor tira e a versão que ele devolve.
    @Test func theSnapshotSeesWhatTheServersSees() async throws {
        let reader = try Self.grader(fresh: false)
        let writers = try (11...12).map { _ in try Self.shared.connect("teste", database: StoreDatabase.gradingName) }
        for c in [reader] + writers { _ = try await c.exec("CREATE SCHEMA IF NOT EXISTS figura; SET search_path = figura, public") }

        for next in 11...13 {
            for eleven in RowHistory.Fate.allCases {
                for twelve in RowHistory.Fate.allCases {
                    let history = RowHistory(next: next, eleven: eleven, twelve: twelve)
                    _ = try await reader.exec("DROP TABLE IF EXISTS hist; CREATE TABLE hist (id int PRIMARY KEY, v text)")
                    let base = try #require(try await reader.exec("INSERT INTO hist VALUES (2, 'b') RETURNING pg_current_xact_id()").rows[0][0].flatMap(Int.init)) - 10

                    var seen: [[String?]] = []
                    for (i, xid) in RowHistory.xids.dropFirst().enumerated() {
                        if next == xid { seen = try await snapshot(reader) }
                        // A 12 esperaria pela 11, e aqui não chega a começar.
                        guard xid == 11 || eleven != .running else { continue }
                        _ = try await writers[i].exec("BEGIN; UPDATE hist SET v = '\(xid == 11 ? "b2" : "b3")' WHERE id = 2")
                        switch history.fate(xid) {
                        case .committed: _ = try await writers[i].exec("COMMIT")
                        case .aborted: _ = try await writers[i].exec("ROLLBACK")
                        case .running: break
                        }
                    }
                    if next == 13 { seen = try await snapshot(reader) }
                    for writer in writers { _ = try await writer.exec("COMMIT") }
                    let later = try await reader.exec("SELECT v FROM hist").rows
                    _ = try await reader.exec("COMMIT")

                    let value = history.versions.first { history.verdict($0).visible }?.value
                    #expect(seen[0] == ["\(history.snapshot.xmin + base)", "\(history.snapshot.xmax + base)", value], "\(history)")
                    #expect(later == [[value]], "a foto não muda depois: \(history)")
                }
            }
        }
        _ = try await reader.exec("DROP SCHEMA figura CASCADE; RESET search_path")
    }

    private func snapshot(_ c: PGConnection) async throws -> [[String?]] {
        try await c.exec("""
            BEGIN ISOLATION LEVEL REPEATABLE READ;
            SELECT pg_snapshot_xmin(pg_current_snapshot()), pg_snapshot_xmax(pg_current_snapshot()), (SELECT v FROM hist WHERE id = 2)
            """).rows
    }

    /// O que sobra depois do `VACUUM` com a sessão esquecida aberta, e depois do `COMMIT` dela.
    @Test(arguments: HorizonStory.Session.allCases) func theHorizonHoldsWhatTheServerHolds(_ session: HorizonStory.Session) async throws {
        let c = try Self.grader(fresh: false), forgotten = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        _ = try await c.exec("""
            CREATE SCHEMA figura; SET search_path = figura, public;
            CREATE TABLE auditoria (x int); CREATE TABLE contador (id int PRIMARY KEY, n int); INSERT INTO contador VALUES (1, 0)
            """)
        _ = try await forgotten.exec("SET search_path = figura, public")
        let story = HorizonStory(session)
        for (act, moment) in zip(HorizonStory.acts, story.moments) {
            switch act {
            case .opens:
                _ = try await forgotten.exec(session == .repeatableRead || session == .repeatableReadLate ? "BEGIN ISOLATION LEVEL REPEATABLE READ" : "BEGIN")
                if session == .wroteElsewhere { _ = try await forgotten.exec("INSERT INTO auditoria VALUES (1)") }
                if session == .readCommitted || session == .repeatableRead { _ = try await forgotten.exec("SELECT n FROM contador") }
            case .tenUpdates, .tenMore:
                for _ in 0..<10 { _ = try await c.exec("UPDATE contador SET n = n + 1") }
                if act == .tenUpdates, session == .repeatableReadLate { _ = try await forgotten.exec("SELECT n FROM contador") }
            case .vacuum, .vacuumAgain: _ = try await c.exec("VACUUM contador")
            case .commits: _ = try await forgotten.exec("COMMIT")
            }
            let found = try await c.exec("SELECT count(*) FROM heap_page_items(get_raw_page('contador', 0)) WHERE lp_flags = 1").rows
            #expect(found == [["\(moment.versions.count)"]], "\(act)")
        }
        _ = try await c.exec("DROP SCHEMA figura CASCADE; RESET search_path")
    }
}
