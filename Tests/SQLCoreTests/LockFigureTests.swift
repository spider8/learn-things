import Foundation
import Testing
@testable import SQLCore

struct DeadlockStoryTests {
    @Test func theClockPicksTheVictim() {
        func story(_ order: DeadlockStory.Order, _ pause: Double) -> DeadlockStory { DeadlockStory(order, pause: pause, accounts: ("conta 1", "conta 2")) }
        #expect(story(.crossed, 0.2).victim == "A")
        #expect(story(.crossed, 2).victim == "B")
        for order in DeadlockStory.Order.allCases {
            for pause in [0.2, 2] {
                let story = story(order, pause)
                #expect(story.seconds.count == story.script.steps.count)
                #expect(story.seconds == story.seconds.sorted())
                let closed = story.script.moments.contains { $0.table.deadlock(of: "A") != nil }
                #expect(closed == (story.victim != nil))
                #expect(story.script.moments.last!.waiting.isEmpty)
            }
        }
    }
}

extension DatabaseTests {
    /// Sessions that stop in the middle of a command, and a third one that watches.
    final class Sessions: @unchecked Sendable {
        let watcher: PGConnection
        var connections: [String: PGConnection] = [:]
        var pids: [String: String] = [:]
        var running: [String: Task<[[String?]], Error>] = [:]

        init(_ names: [String], setup: String) async throws {
            watcher = try DatabaseTests.shared.connect("teste", database: StoreDatabase.gradingName)
            _ = try await watcher.exec("DROP SCHEMA IF EXISTS figura CASCADE; CREATE SCHEMA figura; SET search_path = figura, public; \(setup)")
            for name in names {
                let c = try DatabaseTests.shared.connect("teste", database: StoreDatabase.gradingName)
                pids[name] = try await c.exec("SET search_path = figura, public; SELECT pg_backend_pid()").rows[0][0]
                connections[name] = c
            }
        }

        func run(_ name: String, _ sql: String) async throws -> [[String?]] { try await connections[name]!.exec(sql).rows }

        /// Sends the command and returns when it finishes or starts waiting.
        func send(_ name: String, _ sql: String) async throws {
            let c = connections[name]!
            let done = Flag()
            running[name] = Task { defer { done.raised = true }; return try await c.exec(sql).rows }
            for _ in 0..<500 {
                if done.raised { return }
                if try await blockers(of: name) != [] { return }
                try await Task.sleep(for: .milliseconds(10))
            }
            Issue.record("\(name) neither stopped nor finished: \(sql)")
        }

        func blockers(of name: String) async throws -> [String] {
            let found = try await watcher.exec("SELECT unnest(pg_blocking_pids(\(pids[name]!)))").rows.map { $0[0] }
            return pids.filter { found.contains($0.value) }.map(\.key).sorted()
        }

        func event(of name: String) async throws -> String? {
            try await watcher.exec("SELECT wait_event FROM pg_stat_activity WHERE pid = \(pids[name]!)").rows[0][0]
        }

        /// A transaction forgotten open would hold `DROP SCHEMA` forever.
        func close() async throws {
            for c in connections.values { _ = try? await c.exec("ROLLBACK") }
            _ = try await watcher.exec("DROP SCHEMA figura CASCADE; RESET search_path")
        }
    }

    final class Flag: @unchecked Sendable { var raised = false }

    /// The mode each command in the figure asks for, read from `pg_locks` while it waits.
    @Test func commandsAskForTheirMode() async throws {
        let s = try await Sessions(["A", "B"], setup: "")
        for command in LockCommand.allCases {
            _ = try await s.watcher.exec("""
                DROP TABLE IF EXISTS target CASCADE; DROP TABLE IF EXISTS parent; DROP MATERIALIZED VIEW IF EXISTS summary;
                CREATE TABLE parent (id int PRIMARY KEY); CREATE TABLE target (id int PRIMARY KEY, parent int, CONSTRAINT c CHECK (id > 0) NOT VALID);
                CREATE MATERIALIZED VIEW summary AS SELECT id FROM target; CREATE UNIQUE INDEX ON summary (id)
                """)
            let target = command == .refreshConcurrently ? "summary" : "target"
            let sql = switch command {
            case .select: "SELECT * FROM target"
            case .selectForUpdate: "SELECT * FROM target FOR UPDATE"
            case .update: "UPDATE target SET parent = 1"
            case .vacuum: "VACUUM target"
            case .analyze: "ANALYZE target"
            case .createIndexConcurrently: "CREATE INDEX CONCURRENTLY ON target (parent)"
            case .validate: "ALTER TABLE target VALIDATE CONSTRAINT c"
            case .createIndex: "CREATE INDEX ON target (parent)"
            case .addForeignKey: "ALTER TABLE target ADD FOREIGN KEY (parent) REFERENCES parent"
            case .refreshConcurrently: "REFRESH MATERIALIZED VIEW CONCURRENTLY summary"
            case .addColumn: "ALTER TABLE target ADD COLUMN channel text"
            case .truncate: "TRUNCATE target"
            }
            // `EXCLUSIVE` lets through the `ACCESS SHARE` that `VACUUM` and `ANALYZE` take first,
            // to find the table by name. A `LOCK TABLE` can't reach a materialized view; an `ALTER`
            // on it takes the strongest mode.
            _ = try await s.run("A", target == "target" ? "BEGIN; LOCK TABLE target IN \(command == .select ? "ACCESS EXCLUSIVE" : "EXCLUSIVE") MODE" : "BEGIN; ALTER MATERIALIZED VIEW summary RENAME COLUMN id TO n; ALTER MATERIALIZED VIEW summary RENAME COLUMN n TO id")
            try await s.send("B", sql)
            let asked = try await s.watcher.exec("SELECT mode FROM pg_locks WHERE pid = \(s.pids["B"]!) AND NOT granted AND relation = '\(target)'::regclass").rows
            #expect(asked == [[command.mode.catalogName]], "\(command.name)")
            _ = try await s.run("A", "COMMIT")
            _ = try await s.running["B"]!.value
        }
        try await s.close()
    }

    /// Four sessions on the same row: who waits, for whom and on which lock, until the order is no
    /// longer guaranteed.
    @Test func theRowQueueIsTheServers() async throws {
        let story = RowWaitStory()
        let s = try await Sessions(["A", "B", "C", "D"], setup: "CREATE TABLE accounts (id int PRIMARY KEY, balance int); INSERT INTO accounts VALUES (1, 999)")
        for name in s.pids.keys { _ = try await s.run(name, "BEGIN") }
        for (index, step) in story.script.steps.prefix(5).enumerated() {
            if step.sql == "COMMIT" {
                _ = try await s.run(step.session, step.sql)
                _ = try await s.running["B"]!.value
                try await Task.sleep(for: .milliseconds(300))
            } else {
                try await s.send(step.session, step.sql)
            }
            let moment = story.script.moments[index]
            for name in s.pids.keys {
                #expect(try await s.blockers(of: name) == moment.table.blockers(of: name).sorted(), "\(name) no passo \(index)")
                guard moment.waiting[name] != nil else { continue }
                let awaited = moment.table.objects.first { $0.queue.contains { $0.session == name } }?.name
                #expect(try await s.event(of: name) == awaited, "\(name) no passo \(index)")
            }
        }
        _ = try await s.run("B", "COMMIT")
        try await Task.sleep(for: .milliseconds(300))
        let c = try await s.blockers(of: "C"), d = try await s.blockers(of: "D")
        #expect((c == ["D"] && d == []) || (c == [] && d == ["C"]))
        for name in c == [] ? ["C", "D"] : ["D", "C"] {
            _ = try await s.running[name]!.value
            _ = try await s.run(name, "COMMIT")
        }
        #expect(try await s.watcher.exec("SELECT balance FROM accounts").rows == [["1003"]])
        try await s.close()
    }

    /// The three ways of taking a job off the queue, with and without worker A crashing.
    @Test(arguments: JobQueueStory.Pick.allCases, [false, true]) func theJobQueueIsTheServers(_ pick: JobQueueStory.Pick, _ falls: Bool) async throws {
        let story = JobQueueStory(pick, falls: falls)
        let s = try await Sessions(JobQueueStory.workers, setup: """
            CREATE TABLE jobs (id int PRIMARY KEY, status text NOT NULL, worker text);
            INSERT INTO jobs SELECT g, 'pendente' FROM generate_series(1, \(JobQueueStory.count)) g
            """)
        var ended: Set<String> = []
        for (moment, actor) in zip(story.moments, story.actors) {
            guard let actor else { continue }
            if s.running[actor] == nil {
                _ = try await s.run(actor, "BEGIN")
                try await s.send(actor, pick.sql(worker: actor))
            } else {
                _ = try await s.running[actor]!.value
                _ = try await s.run(actor, moment.hands[actor] == .fell ? "ROLLBACK" : "COMMIT")
                ended.insert(actor)
            }
            // A worker that comes back empty-handed ends the transaction, so the next one doesn't
            // wait for it.
            for worker in JobQueueStory.workers where moment.hands[worker] == .empty && !ended.contains(worker) {
                #expect(try await s.running[worker]!.value == [])
                _ = try await s.run(worker, "COMMIT")
                ended.insert(worker)
            }
            try await Task.sleep(for: .milliseconds(150))
            for worker in JobQueueStory.workers {
                let waits = try await s.blockers(of: worker) != []
                if case .waits = moment.hands[worker] { #expect(waits, "\(worker) devia esperar") } else { #expect(!waits, "\(worker) should not wait") }
                if case .works(let job) = moment.hands[worker] { #expect(try await s.running[worker]!.value == [["\(job)"]]) }
            }
            let done = try await s.watcher.exec("SELECT id, worker FROM jobs WHERE status <> 'pendente' ORDER BY id").rows
            #expect(done == moment.jobs.enumerated().compactMap { if case .done(let worker) = $1 { ["\($0 + 1)", worker] } else { nil } })
        }
        try await s.close()
    }

    /// The two transfers with the detector five times faster, and the pause in the same proportion.
    @Test(arguments: DeadlockStory.Order.allCases, [0.2, 2]) func theVictimIsTheServers(_ order: DeadlockStory.Order, _ pause: Double) async throws {
        let story = DeadlockStory(order, pause: pause, accounts: ("conta 1", "conta 2"))
        let s = try await Sessions(["A", "B"], setup: "CREATE TABLE accounts (id int PRIMARY KEY, balance int); INSERT INTO accounts VALUES (1, 100), (2, 100)")
        for name in ["A", "B"] { _ = try await s.run(name, "SET deadlock_timeout = '200ms'; BEGIN") }
        let start = ContinuousClock.now
        for (index, step) in story.script.steps.enumerated() {
            try await Task.sleep(until: start + .seconds(story.seconds[index] / 5), clock: .continuous)
            switch step.action {
            case .request:
                if let before = s.running[step.session] { _ = try await before.value }
                try await s.send(step.session, step.sql)
                #expect(try await s.blockers(of: step.session) == story.script.moments[index].table.blockers(of: step.session))
            case .fail:
                await #expect(throws: PGError.self) { _ = try await s.running[step.session]!.value }
                _ = try await s.run(step.session, "ROLLBACK")
            case .end:
                _ = try await s.running[step.session]!.value
                _ = try await s.run(step.session, step.sql)
            case .run: break
            }
        }
        let expected = story.victim == nil ? [["110"], ["90"]] : story.victim == "A" ? [["120"], ["80"]] : [["90"], ["110"]]
        #expect(try await s.watcher.exec("SELECT balance FROM accounts ORDER BY id").rows == expected)
        try await s.close()
    }
}
