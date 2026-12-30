import Foundation
import LearnCore
import Testing
@testable import SQLCore
@testable import SQLUI

/// O modo livre do laboratório de concorrência, com duas sessões de verdade no servidor dos testes.
extension DatabaseTests {
    @MainActor private static func freeLab() throws -> (lab: ConcurrencyLab, db: DatabaseService) {
        let db = DatabaseService(ready: shared, language: .pt)
        let lab = try ConcurrencyLab(language: .pt, content: ConcurrencyContent.load(from: ResourceLocator.content(.pt)))
        lab.bind(db)
        lab.mode = .free
        return (lab, db)
    }

    @MainActor private static func run(_ lab: ConcurrencyLab, _ side: ConcurrencySide, _ sql: String) async throws -> ConcurrencyLab.Entry {
        lab.run(side, sql)
        for _ in 0..<400 where lab.isBusy(side) { try await Task.sleep(for: .milliseconds(25)) }
        try await Task.sleep(for: .milliseconds(300))
        return try #require(lab.entries.last)
    }

    private static func failure(_ entry: ConcurrencyLab.Entry) -> PGError? {
        if case .failed(let error) = entry.state { error } else { nil }
    }

    @MainActor @Test func setTransactionStillWorksAfterBegin() async throws {
        let (lab, _) = try Self.freeLab()
        for sql in ["BEGIN;", "SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;", "SELECT estoque FROM produtos WHERE id = 1;"] {
            let entry = try await Self.run(lab, .a, sql)
            #expect(Self.failure(entry) == nil, "\(sql) \(entry.state)")
        }
        // A foto é a da consulta do aluno, e não a de uma leitura do painel.
        _ = try await Self.run(lab, .b, "UPDATE produtos SET estoque = estoque + 5 WHERE id = 1;")
        let again = try await Self.run(lab, .a, "SELECT current_setting('transaction_isolation');")
        guard case .done(let results) = again.state else { return #expect(Bool(false)) }
        #expect(results.last?.rows == [["repeatable read"]])
        #expect(lab.versions.count { $0.seenBy.contains(.a) } == 1 && lab.versions.count { $0.seenBy.contains(.b) } == 1)
        #expect(Set(lab.versions.flatMap(\.seenBy)).count == 2 && lab.versions.allSatisfy { $0.seenBy.count < 2 })
        await lab.finish()
        try Self.shared.reset()
    }

    @MainActor @Test func aClosedConnectionIsSaidAndTheCommitDoesNotLie() async throws {
        let (lab, _) = try Self.freeLab()
        _ = try await Self.run(lab, .a, "BEGIN;")
        _ = try await Self.run(lab, .a, "UPDATE produtos SET estoque = 999 WHERE id = 1;")
        let pid = try #require(lab.pids[.a])
        _ = try await Self.run(lab, .b, "SELECT pg_terminate_backend(\(pid));")
        #expect(lab.states[.a] == ConcurrencyLab.closed)
        let next = try await Self.run(lab, .a, "SELECT 1;")
        #expect(Self.failure(next)?.code == "57P01" && Self.failure(next)?.message.contains("desfeito a transação") == true)
        let commit = try await Self.run(lab, .a, "COMMIT;")
        #expect(commit.notices == ["WARNING:  there is no transaction in progress"])
        #expect(lab.pids[.a] != pid && lab.states[.a] == "idle")
        await lab.finish()
    }

    @MainActor @Test func aFinishedStatementLeavesTheSessionIdle() async throws {
        let (lab, _) = try Self.freeLab()
        let index = try await Self.run(lab, .a, "CREATE INDEX CONCURRENTLY sobra_idx ON produtos (estoque);")
        #expect(Self.failure(index) == nil && lab.states[.a] == "idle")
        _ = try await Self.run(lab, .a, "DROP INDEX CONCURRENTLY sobra_idx;")
        await lab.finish()
    }

    /// Um SET de sessão que o aluno gravou no Editor mudava o que os cartões do guia respondiam.
    @MainActor @Test func theEditorHasItsOwnSession() async throws {
        let db = DatabaseService(ready: Self.shared)
        let set = try await db.run(QueryTicket(), in: .editor) { c in
            try ScriptRunner.run(c, "SET SESSION CHARACTERISTICS AS TRANSACTION READ ONLY", mode: .commit)
        }
        #expect(set.error == nil)
        let card = try await db.run(QueryTicket()) { c in try ScriptRunner.run(c, "UPDATE produtos SET estoque = 1 WHERE id = 1", mode: .rollback) }
        #expect(card.error == nil)
    }
}
