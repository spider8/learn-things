import Foundation
import LearnCore
import Testing
@testable import SQLCore

/// The lock model of the chapter 20 figures, against the lab recordings. Doesn't use the server.
struct LockTableTests {
    private struct Lab: Decodable {
        struct Step: Decodable {
            struct Wait: Decodable, Equatable { let who: String; let on: [String] }
            let s: String
            let waits: [Wait]?
        }
        let steps: [Step]
    }

    private func recorded(_ id: String) throws -> [[String: [String]]] {
        let data = try Data(contentsOf: ResourceLocator.content(.pt).appending(path: "labs.json"))
        let labs = try JSONDecoder().decode([String: Lab].self, from: data)
        return try #require(labs[id]).steps.map { Dictionary(uniqueKeysWithValues: ($0.waits ?? []).map { ($0.who, $0.on) }) }
    }

    private func waits(_ script: LockScript) -> [[String: [String]]] {
        script.moments.map { moment in Dictionary(uniqueKeysWithValues: moment.waiting.keys.map { ($0, moment.table.blockers(of: $0)) }) }
    }

    @Test func theModelWaitsLikeTheRecordings() throws {
        let read = LockMode.table(.accessShare), alter = LockMode.table(.accessExclusive), write = LockMode.table(.rowExclusive)
        let classic = LockScript(sessions: ["A", "B", "C"], [
            .init("A", "BEGIN", .run), .init("A", "SELECT", .request([("orders", read)])),
            .init("B", "ALTER", .request([("orders", alter)], alone: true)), .init("C", "SELECT", .request([("orders", read)], alone: true)),
            .init("A", "COMMIT", .end), .init("C", "SELECT", .run),
        ])
        // After A's COMMIT, the recording already shows B and C ready; here C still waits for B,
        // which holds the lock.
        #expect(Array(waits(classic).prefix(4)) == Array(try recorded("c20-lab6").prefix(4)))
        #expect(classic.moments[4].woken == ["B"])
        #expect(classic.moments[5].waiting.isEmpty)

        let index = LockScript(sessions: ["A", "B", "C"], [
            .init("A", "BEGIN", .run), .init("A", "UPDATE", .request([("events", write)])),
            .init("B", "CREATE INDEX", .request([("events", .table(.share))], alone: true)), .init("C", "INSERT", .request([("events", write)], alone: true)),
        ])
        #expect(waits(index) == Array(try recorded("c20-lab8").prefix(4)))
        let concurrently = LockScript(sessions: ["A", "B", "C"], [
            .init("A", "BEGIN", .run), .init("A", "UPDATE", .request([("events", write), ("transação de A", .table(.exclusive))])),
            .init("B", "CIC", .request([("events", .table(.shareUpdateExclusive)), ("transação de A", .table(.share))], alone: true)),
            .init("C", "INSERT", .request([("events", write)], alone: true)), .init("A", "COMMIT", .end),
        ])
        #expect(waits(concurrently) == Array(try recorded("c20-lab8")[6...10]))
    }

    @Test func rowLocksWaitLikeTheRecordings() throws {
        let change = LockMode.row(.forNoKeyUpdate), reference = LockMode.row(.forKeyShare), key = LockMode.row(.forUpdate)
        let parent = LockScript(sessions: ["A", "B", "C"], [
            .init("A", "BEGIN", .run), .init("A", "UPDATE", .request([("pai 1", change)])),
            .init("B", "BEGIN", .run), .init("B", "INSERT", .request([("pai 1", reference)])),
            .init("C", "SELECT FOR UPDATE", .request([("pai 1", key)], alone: true)),
            .init("B", "COMMIT", .end), .init("A", "COMMIT", .end),
            .init("A", "BEGIN", .run), .init("A", "UPDATE id", .request([("pai 2", key)])),
            .init("B", "INSERT", .request([("pai 2", reference)], alone: true)), .init("A", "ROLLBACK", .end),
        ])
        #expect(waits(parent) == (try recorded("c20-lab1")))

        let first = LockScript(sessions: ["A", "B"], [
            .init("A", "BEGIN", .run), .init("A", "-10", .request([("conta 1", change)])),
            .init("B", "BEGIN", .run), .init("B", "-20", .request([("conta 2", change)])),
            .init("A", "+10", .request([("conta 2", change)])),
        ])
        #expect(waits(first) == Array(try recorded("c20-lab5").prefix(5)))
        let ordered = LockScript(sessions: ["A", "B"], [
            .init("A", "BEGIN", .run), .init("A", "FOR NO KEY UPDATE", .request([("conta 1", change), ("conta 2", change)])),
            .init("B", "BEGIN", .run), .init("B", "FOR NO KEY UPDATE", .request([("conta 1", change), ("conta 2", change)])),
            .init("A", "-10", .run), .init("A", "+10", .run), .init("A", "COMMIT", .end),
        ])
        #expect(waits(ordered) == Array(try recorded("c20-lab5")[8...14]))
    }

    /// A holder of a lock that blocks the first in line goes ahead of it.
    @Test func anOwnerIsNotStuckBehindItsOwnWaiter() {
        var table = LockTable()
        let read = table.request("A", "t", .table(.accessShare)), alter = table.request("B", "t", .table(.accessExclusive))
        let write = table.request("A", "t", .table(.rowExclusive)), late = table.request("C", "t", .table(.accessShare))
        #expect([read, alter, write, late] == [true, false, true, false])
        let woken = table.release("A")
        #expect(woken == ["B"])
        #expect(table.blockers(of: "C") == ["B"])
    }

    @Test(arguments: LockQueueStory.Migration.allCases, LockQueueStory.Opened.allCases)
    func whoStopsInTheQueue(_ migration: LockQueueStory.Migration, _ opened: LockQueueStory.Opened) {
        let story = LockQueueStory(migration, opened: opened, limited: false, table: "orders", transaction: "transação de A")
        let expected: [String: [String]] = switch (migration, opened) {
        case (.addColumn, _): ["B": ["A"], "C": ["B"], "D": ["B"], "E": ["B"]]
        case (.createIndex, .report): ["D": ["B"]]
        case (.createIndex, .update): ["B": ["A"], "D": ["B"]]
        case (.concurrently, .update): ["B": ["A"]]
        default: [:]
        }
        #expect(waits(story.script)[4] == expected)
        #expect(story.script.moments.last?.waiting.isEmpty == true)
        let limited = LockQueueStory(migration, opened: opened, limited: true, table: "orders", transaction: "transação de A")
        #expect(limited.stalled(at: limited.script.steps.count - 1) <= max(LockQueueStory.timeout, expected["B"] == nil ? story.stalled(at: story.script.steps.count - 1) : 0))
    }
}

extension DatabaseTests {
    /// The two conflict matrices, each pair with two connections and `NOWAIT`.
    @Test func lockMatricesAreTheServers() async throws {
        let one = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        let two = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        for held in TableLock.allCases {
            _ = try await one.exec("BEGIN; LOCK TABLE c20.accounts IN \(held.name) MODE")
            let name = try await one.exec("SELECT mode FROM pg_locks WHERE pid = pg_backend_pid() AND relation = 'c20.accounts'::regclass").rows
            #expect(name == [[held.catalogName]])
            for asked in TableLock.allCases {
                #expect(await refuses(two, "LOCK TABLE c20.accounts IN \(asked.name) MODE NOWAIT") == asked.conflicts(with: held), "\(asked.name) with \(held.name)")
            }
            _ = try await one.exec("ROLLBACK")
        }
        for held in RowLock.allCases {
            _ = try await one.exec("BEGIN; SELECT 1 FROM c20.accounts WHERE id = 1 \(held.name)")
            for asked in RowLock.allCases {
                #expect(await refuses(two, "SELECT 1 FROM c20.accounts WHERE id = 1 \(asked.name) NOWAIT") == asked.conflicts(with: held), "\(asked.name) with \(held.name)")
            }
            _ = try await one.exec("ROLLBACK")
        }
    }

    private func refuses(_ connection: PGConnection, _ sql: String) async -> Bool {
        defer { _ = try? connection.execNow("ROLLBACK") }
        do {
            _ = try await connection.exec("BEGIN; \(sql)")
            return false
        } catch let error as PGError {
            #expect(error.code == "55P03")
            return true
        } catch {
            return false
        }
    }
}
