import Foundation
import Testing
@testable import SQLCore

struct IsolationStoryTests {
    @Test func theMatrixIsTheOneInTheText() {
        func row(_ anomaly: AnomalyStory.Anomaly) -> [AnomalyStory.Verdict] { IsolationLevel.allCases.map { AnomalyStory(anomaly, at: $0).verdict } }
        #expect(row(.changingRead) == [.happens, .prevented, .prevented])
        #expect(row(.phantom) == [.happens, .prevented, .prevented])
        #expect(row(.readSkew) == [.happens, .prevented, .prevented])
        #expect(row(.lostUpdate) == [.happens, .refused, .refused])
        #expect(row(.writeSkew) == [.happens, .happens, .refused])
    }

    /// The band grows with the wait and ends at the error.
    @Test func thePictureLastsWhatTheLevelSays() {
        #expect(AnomalyStory(.changingRead, at: .readCommitted).bands(of: "A") == [0...0, 2...2, 4...4])
        #expect(AnomalyStory(.changingRead, at: .repeatableRead).bands(of: "A") == [0...5])
        #expect(AnomalyStory(.lostUpdate, at: .readCommitted).bands(of: "B") == [1...1, 3...4])
        #expect(AnomalyStory(.lostUpdate, at: .serializable).bands(of: "B") == [1...4])
    }

    @Test func theCommitAnswersWhereTheSettingSays() {
        for setting in CommitStory.Setting.allCases {
            let story = CommitStory(setting)
            #expect(Set(story.events) == Set(CommitStory.Event.allCases))
            let ok = story.events.firstIndex(of: .answered)!
            #expect(story.afterRestart(at: ok) == (setting == .off ? .lost : .kept))
            #expect(story.afterFailover(at: ok) == ([.off, .local].contains(setting) ? .lost : .kept))
        }
    }
}

extension DatabaseTests {
    /// Each step of the fifteen stories, with the server's result, wait and error.
    @Test(arguments: AnomalyStory.Anomaly.allCases, IsolationLevel.allCases)
    func theAnomaliesAreTheServers(_ anomaly: AnomalyStory.Anomaly, _ level: IsolationLevel) async throws {
        let story = AnomalyStory(anomaly, at: level), duty = anomaly == .writeSkew
        let rows = story.start.enumerated().map { duty ? "('\($1.name)', \($1.value == 1))" : "(\($0 + 1), '\($1.name)', \($1.value))" }.joined(separator: ", ")
        let s = try await Sessions(["A", "B"], setup: duty
            ? "CREATE TABLE on_call_shifts (doctor text PRIMARY KEY, on_call bool); INSERT INTO on_call_shifts VALUES \(rows)"
            : "CREATE TABLE accounts (id int PRIMARY KEY, holder text, balance int); INSERT INTO accounts VALUES \(rows)")
        for name in ["A", "B"] where !(anomaly == .phantom && name == "B") { _ = try await s.run(name, story.begin) }
        for (index, step) in story.steps.enumerated() {
            try await s.send(step.session, step.sql)
            // The one that was waiting finishes along with the `COMMIT` that released it.
            for i in 0...index where i == index || story.moments[index - 1].outcomes[i] == .waits {
                let who = story.steps[i].session, outcome = story.moments[index].outcomes[i]
                if outcome == .waits {
                    #expect(try await s.blockers(of: who) != [], "\(step.sql)")
                    continue
                }
                let result = await s.running[who]!.result
                switch outcome {
                case .value(let value): #expect(try result.get().map { $0.map { $0 ?? "" }.joined(separator: " | ") } == [value], "\(step.sql)")
                case .failed: #expect(throws: PGError.self) { try result.get() }
                    if case .failure(let error as PGError) = result { #expect(error.code == "40001") }
                default: #expect(throws: Never.self, "\(step.sql)") { try result.get() }
                }
            }
            let table = try await s.watcher.exec(duty ? "SELECT doctor, on_call::int FROM on_call_shifts ORDER BY doctor" : "SELECT holder, balance FROM accounts ORDER BY id").rows
            #expect(table.map { "\($0[0]!) \($0[1]!)" } == story.moments[index].table.map { "\($0.name) \($0.value)" }, "\(step.sql)")
        }
        try await s.close()
    }

    @Test(arguments: RecheckStory.Command.allCases, [IsolationLevel.readCommitted, .repeatableRead])
    func theRecheckIsTheServers(_ command: RecheckStory.Command, _ level: IsolationLevel) async throws {
        let story = RecheckStory(command, at: level)
        let rows = command.start.enumerated().map { "(\($0 + 1), \($1))" }.joined(separator: ", ")
        let s = try await Sessions(["A", "B"], setup: "CREATE TABLE \(command.table) (id int PRIMARY KEY, \(command.column) int); INSERT INTO \(command.table) VALUES \(rows)")
        _ = try await s.run("A", "BEGIN; \(command.other)")
        _ = try await s.run("B", "BEGIN ISOLATION LEVEL \(level.rawValue)")
        try await s.send("B", command.sql + " RETURNING id")
        #expect(try await s.blockers(of: "B") == ["A"])
        _ = try await s.run("A", "COMMIT")
        let result = await s.running["B"]!.result
        if story.fails {
            if case .failure(let error as PGError) = result { #expect(error.code == "40001") } else { Issue.record("devia cair") }
        } else {
            #expect(try result.get().map { $0[0]! } == story.lines.filter(\.passes).map { "\($0.id)" })
        }
        _ = try await s.run("B", "COMMIT")
        let left = try await s.watcher.exec("SELECT id, \(command.column) FROM \(command.table) ORDER BY id").rows.map { "\($0[0]!) \($0[1]!)" }
        #expect(left == story.lines.compactMap { line in line.final.map { "\(line.id) \($0)" } })
        try await s.close()
    }

    /// The read marks in `pg_locks`, and who fails in the end.
    @Test(arguments: SerializationStory.Case.allCases, [false, true])
    func theReadMarksAreTheServers(_ chosen: SerializationStory.Case, _ indexed: Bool) async throws {
        let story = SerializationStory(chosen, indexed: indexed), shifts = chosen == .otherShifts
        let s = try await Sessions(["A", "B"], setup: shifts
            ? "CREATE TABLE turnos (turno int, doctor text, on_call bool); INSERT INTO turnos SELECT t, m, true FROM generate_series(1, 500) t, unnest(ARRAY['Alice', 'Bob']) m; \(indexed ? "CREATE INDEX ON turnos (turno);" : "") ANALYZE turnos"
            : "CREATE TABLE on_call_shifts (doctor text PRIMARY KEY, on_call bool); INSERT INTO on_call_shifts VALUES ('Alice', true), ('Bob', true), ('Caio', false); ANALYZE on_call_shifts")
        for name in ["A", "B"] { _ = try await s.run(name, "BEGIN ISOLATION LEVEL SERIALIZABLE") }
        for (step, moment) in zip(story.steps, story.moments) {
            do {
                _ = try await s.run(step.session, step.sql)
                #expect(!moment.failed.contains(step.session))
            } catch let error as PGError {
                #expect(moment.failed.contains(step.session) && error.code == "40001")
            }
            guard step.sql.hasPrefix("SELECT") else { continue }
            let marks = try await s.watcher.exec("SELECT locktype, coalesce(page, 0) FROM pg_locks WHERE pid = \(s.pids[step.session]!) AND mode = 'SIReadLock' ORDER BY 1").rows
            let expected: [String] = moment.reads[step.session]!.map { switch $0 { case .row: "tuple"; case .relation: "relation"; case .leaf: "page" } }
            #expect(marks.map { $0[0]! } == expected.sorted())
            for case .leaf(let number) in moment.reads[step.session]! { #expect(marks.contains { $0[0] == "page" && $0[1] == "\(number)" }) }
        }
        #expect(story.moments.last!.failed.isEmpty == (chosen == .onlyOne || shifts && indexed))
        try await s.close()
    }

    /// The xids on the stack, counted from the transaction's, and which ones `ROLLBACK TO` removes from view.
    @Test func theSavepointsAreTheServers() async throws {
        var stack = SavepointStack()
        stack.insert("Davi")
        stack.savepoint("s1")
        stack.insert("Eva")
        stack.savepoint("s2")
        stack.savepoint("s3")
        stack.insert("Fábio")
        stack.release("s2")
        stack.insert("Gina")
        stack.savepoint("s4")
        stack.insert("Hugo")
        stack.rollback(to: "s4")
        stack.insert("Iara")
        let middle = stack
        stack.rollback(to: "s1")
        stack.insert("Júlio")
        let s = try await Sessions(["A"], setup: "CREATE EXTENSION IF NOT EXISTS pageinspect SCHEMA public; CREATE TABLE people (id int, name text, conjuge int)")
        _ = try await s.run("A", "BEGIN")
        func check(_ stack: SavepointStack) async throws {
            let seen = try await s.run("A", "SELECT name FROM people ORDER BY id").map { $0[0]! }
            #expect(seen == stack.rows.filter { !$0.aborted }.map(\.name))
            let xids = try await s.watcher.exec("SELECT t_xmin::text::int FROM heap_page_items(get_raw_page('people', 0)) ORDER BY lp").rows.map { Int($0[0]!)! }
            #expect(xids.map { $0 - xids[0] } == stack.rows.map { $0.xmin - stack.rows[0].xmin })
        }
        for (index, sql) in stack.log.enumerated() {
            _ = try await s.run("A", sql)
            if index + 1 == middle.log.count { try await check(middle) }
        }
        try await check(stack)
        try await s.close()
    }

    @Test(arguments: UniqueCheckStory.Check.allCases) func theUniqueCheckIsTheServers(_ check: UniqueCheckStory.Check) async throws {
        let names = UniqueCheckStory.names.enumerated().map { "(\($0 + 1), '\($1)')" }.joined(separator: ", ")
        let s = try await Sessions(["A"], setup: "CREATE TABLE ranking (position int, player text, UNIQUE (position) \(check == .row ? "" : "DEFERRABLE")); INSERT INTO ranking VALUES \(names)")
        _ = try await s.run("A", "BEGIN; \(check == .commit ? "SET CONSTRAINTS ALL DEFERRED" : "")")
        let fails = if case .failed = UniqueCheckStory(check).moments.last!.phase { true } else { false }
        do {
            _ = try await s.run("A", "UPDATE ranking SET position = position + 1")
            #expect(!fails)
        } catch let error as PGError {
            #expect(fails && error.code == "23505")
        }
        _ = try await s.run("A", "COMMIT")
        try await s.close()
    }
}
