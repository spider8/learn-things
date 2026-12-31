import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// Starts a PostgreSQL just for the tests and runs the reference solutions of every exercise, in
/// both languages: each one must pass its own grader. Slow the first time, when the template
/// database is created. The server lives in Caches, away from the course folder: the tests don't
/// touch the learner's database or create the SQL folder before the app is first opened.
@Suite(.serialized) struct DatabaseTests {
    static let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("LearnThings/sql-tests")

    /// One test process at a time: two would share the server, and the one that finished first
    /// would stop it in the middle of the other ("server closed the connection unexpectedly"). The
    /// second waits here; the lock goes away with the process.
    private static func waitForOtherRuns() {
        try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = open(root.appendingPathComponent("tests.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        precondition(file >= 0, "sem a trava dos testes: \(String(cString: strerror(errno)))")
        while flock(file, LOCK_EX) != 0 { precondition(errno == EINTR, String(cString: strerror(errno))) }
    }

    static let shared: StoreDatabase = {
        waitForOtherRuns()
        let info = try! DatabaseInfo.load(from: ResourceLocator.directory)
        let db = StoreDatabase(server: try! PostgresServer(root: root, port: 54319), info: info)
        let failures = try! db.prepare().failures
        precondition(failures.isEmpty, "setups que falharam: \(failures)")
        // The test server doesn't stay running after the tests. The data stays, so the next run
        // doesn't recreate the template database.
        atexit { try? PostgresServer(root: DatabaseTests.root, port: 54319).stop() }
        return db
    }()

    static func searchPath(forChapter id: String) -> String {
        shared.info.setups[id] != nil ? "\(id), public" : "public"
    }

    /// As in the app: graders use `store_grading`, and plan gradings take a fresh copy.
    static func grader(fresh: Bool) throws -> PGConnection {
        if fresh { try shared.renewGradingCopy() }
        return try shared.connect("teste", database: StoreDatabase.gradingName)
    }

    @Test func aTimeoutIsExplainedInTheVerdict() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.check == .result })
        let c = try Self.grader(fresh: false)
        let verdict = try await c.perform { c in
            try GuideGrader.check(c, exercise, code: "SET LOCAL statement_timeout = '50ms'; SELECT pg_sleep(2)", searchPath: "public", language: .pt)
        }
        #expect(!verdict.ok)
        #expect(verdict.reason.contains("tempo limite") && !verdict.reason.contains("timeout"))
    }

    @Test func runsAScriptAndAPlan() async throws {
        let c = try Self.shared.connect("teste")
        let run = try await c.perform { c in
            try ScriptRunner.tryRun(c, "SELECT ctid, id, name FROM categories WHERE id <= 3 ORDER BY id; UPDATE categories SET name = name WHERE id = 2;")
        }
        #expect(run.error == nil)
        #expect(run.statements.count == 2)
        #expect(run.statements[0].result?.rows.count == 3)
        #expect(run.statements[1].command == "UPDATE 1")
        let plan = try await c.perform { c in try ScriptRunner.tryRun(c, "SELECT * FROM orders p JOIN customers c ON c.id = p.customer_id") }.plan
        #expect(plan?.root.flattened.contains { $0.node.nodeType.contains("Join") || $0.node.nodeType == "Nested Loop" } == true)
        #expect(plan?.executionTime != nil)
    }

    /// The editor in "Roll back": a COMMIT in the text doesn't persist, and what can't be rolled
    /// back doesn't run.
    @Test func undoHoldsEvenWithCommitInTheScript() async throws {
        let c = try Self.grader(fresh: false)
        func pagamentos() async throws -> String? {
            try await c.perform { c in try c.execNow("SELECT count(*) FROM payments").result.rows[0][0] }
        }
        let before = try await pagamentos()
        for script in ["DELETE FROM payments;\nCOMMIT;", "BEGIN; DELETE FROM payments; COMMIT;", "DELETE FROM payments; COMMIT; VACUUM payments;"] {
            let run = try await c.perform { c in try ScriptRunner.run(c, script, mode: .rollback, alwaysUndo: true) }
            #expect(run.mode == .rollback && !run.kept)
            #expect(run.statements.contains { $0.command.hasPrefix("DELETE") })
            #expect(run.error?.code == (script.contains("VACUUM") ? "25001" : nil))
            #expect(try await pagamentos() == before, "gravou: \(script)")
        }
    }

    private static let undoneUpdate = "BEGIN; UPDATE products SET stock = 7 WHERE id = 1; ROLLBACK; "
    static let stockIsSeven = "SELECT stock = 7 FROM products WHERE id = 1"

    /// The learner's ROLLBACK undoes what they asked to undo, inside the app's transaction or outside it.
    @Test(arguments: [
        ("\(undoneUpdate)\(stockIsSeven)", "f"),
        ("UPDATE products SET stock = 7 WHERE id = 1; BEGIN; UPDATE products SET stock = 9 WHERE id = 1; ROLLBACK; \(stockIsSeven)", "t"),
        ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; SAVEPOINT s; UPDATE products SET stock = 9 WHERE id = 1; ROLLBACK TO s; COMMIT; \(stockIsSeven)", "t"),
        ("\(undoneUpdate)BEGIN; UPDATE products SET stock = 7 WHERE id = 1; COMMIT; \(stockIsSeven)", "t"),
        ("\(undoneUpdate)VACUUM products; \(stockIsSeven)", "f"),
        ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; COMMIT; VACUUM products; \(stockIsSeven)", "t"),
    ]) func theScriptsTransactionsCount(_ sql: String, _ seven: String) async throws {
        let c = try Self.grader(fresh: true)
        let run = try await c.perform { c in try ScriptRunner.run(c, sql, nestsTx: true) }
        #expect(run.error == nil && run.last?.rows == [[seven]], "\(run.error?.message ?? "")")
        #expect(run.kept == (sql.contains("VACUUM") && seven == "t"))
        #expect(run.statements.contains { $0.command == "ROLLBACK" } == sql.contains("ROLLBACK"))
        if !sql.contains("VACUUM") {
            let left = try await c.perform { c in try c.execNow(Self.stockIsSeven).result.rows }
            #expect(left == [["f"]])
            let measured = try await c.perform { c in try ScriptRunner.tryRun(c, sql) }
            #expect(measured.last?.rows == [[seven]] && measured.plan != nil, "\(measured.planError ?? "")")
        }
    }

    /// Without an open transaction PostgreSQL only warns, and a deferred constraint is checked at COMMIT.
    @Test func nestedTransactionsAnswerLikeTheServer() async throws {
        let c = try Self.grader(fresh: false)
        let loose = try await c.perform { c in try ScriptRunner.run(c, "COMMIT; BEGIN; BEGIN; ROLLBACK;", nestsTx: true) }
        #expect(loose.notices == ["WARNING:  there is no transaction in progress", "WARNING:  there is already a transaction in progress"])
        let late = try await c.perform { c in
            try ScriptRunner.run(c, """
                CREATE TABLE mother (id int PRIMARY KEY); CREATE TABLE filha (mother_id int REFERENCES mother DEFERRABLE INITIALLY DEFERRED);
                BEGIN; INSERT INTO filha VALUES (1); INSERT INTO mother VALUES (1); COMMIT;
                BEGIN; INSERT INTO filha VALUES (2); COMMIT;
                """, nestsTx: true)
        }
        #expect(late.error?.code == "23503" && late.errorStatement?.words == "COMMIT" && late.statements.count { $0.command == "COMMIT" } == 1)
    }

    /// Roles and ALTER SYSTEM belong to the whole server: dropping the copy isn't enough to get rid of them.
    @Test func aDiscardedCopyLeavesNothingInTheServer() async throws {
        let c = try Self.grader(fresh: true)
        let (before, run) = try await c.perform { c in
            (try ServerState(c), try ScriptRunner.run(c, "BEGIN; CREATE ROLE leftover; COMMIT; ALTER SYSTEM SET work_mem = '5MB'; VACUUM products; SET lock_timeout = '3s';", nestsTx: true))
        }
        #expect(run.error == nil && run.kept)
        #expect(try await c.perform { c in try c.execNow("SHOW lock_timeout").result.rows } == [["0"]], "the SET stayed in the session")
        #expect(try await c.perform { c in try ServerState(c) } != before)
        try Self.shared.renewGradingCopy(restoring: before)
        let after = try Self.grader(fresh: false)
        #expect(try await after.perform { c in try ServerState(c) } == before)
    }

    /// The libpq message came out with loose accents ("conex~ao").
    @Test func aDroppedConnectionIsExplained() async throws {
        let c = try Self.grader(fresh: false)
        await #expect(throws: PGError.self) { try await c.perform { c in _ = try c.execNow("SELECT pg_terminate_backend(pg_backend_pid())") } }
        #expect(!c.isAlive)
        do { try await c.exec("SELECT 1") } catch let e as PGError { #expect(e.code == "08006" && !e.message.contains("~")) }
    }

    /// ROLLBACK doesn't remove prepared statements or release session locks: without cleanup, the
    /// second run of the same example failed with 42P05.
    @Test func undoAlsoCoversWhatRollbackDoesNot() async throws {
        let c = try Self.shared.connect("teste")
        for _ in 1...2 {
            let run = try await c.perform { c in
                try ScriptRunner.run(c, "PREPARE leftover AS SELECT 1; EXECUTE leftover; SELECT pg_advisory_lock(4242);", mode: .rollback)
            }
            #expect(run.error == nil)
        }
        let left = try await c.perform { c in
            try c.execNow("SELECT (SELECT count(*) FROM pg_prepared_statements) + (SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND pid = pg_backend_pid())").result.rows[0][0]
        }
        #expect(left == "0")
    }

    /// A write's plan is measured over the rows it found, not over the ones left.
    @Test(arguments: [
        ("DELETE FROM order_items WHERE order_id = 1", "Delete"),
        ("DELETE FROM order_items RETURNING *", "Delete"),
        ("UPDATE products SET stock = stock + 1", "Update"),
        ("INSERT INTO categories (id, name) VALUES (9001, 'Nova')", "Insert"),
        ("WITH d AS (DELETE FROM order_items RETURNING *) SELECT count(*) FROM d", "Aggregate"),
        ("SELECT 1; UPDATE products SET stock = 0; SHOW work_mem", "Update"),
    ]) func writesHaveAPlan(_ sql: String, _ root: String) async throws {
        let c = try Self.grader(fresh: false)
        let run = try await c.perform { c in try ScriptRunner.tryRun(c, sql) }
        #expect(run.error == nil && run.planError == nil)
        let plan = try #require(run.plan)
        #expect(plan.root.displayName == root)
        let read = plan.root.flattened.map(\.node).last?.actualRows ?? 0
        #expect(read > 0, "measured after the statement had already run")
        let left = try await c.perform { c in try c.execNow("SELECT count(*) FROM order_items WHERE order_id = 1").result.rows[0][0] }
        #expect(left != "0")
    }

    /// libpq translated "DICA" according to the system language and left "WARNING" in English, in
    /// the same notice.
    @Test func noticeLabelsAreInOneLanguage() async throws {
        let c = try Self.grader(fresh: false)
        let run = try await c.perform { c in
            try ScriptRunner.run(c, "DO $$ BEGIN RAISE WARNING 'cuidado' USING DETAIL = 'o detalhe', HINT = 'a dica'; RAISE NOTICE 'oi'; END $$;")
        }
        #expect(run.notices == ["WARNING:  cuidado\nDETAIL:  o detalhe\nHINT:  a dica", "NOTICE:  oi"])
    }

    @Test func aScriptWithOnlyCommentsRunsNothing() async throws {
        let c = try Self.grader(fresh: false)
        let run = try await c.perform { c in try ScriptRunner.run(c, "-- nada\n") }
        #expect(run.statements.isEmpty && run.error == nil && run.internalError == nil)
    }

    /// A command with no rows after the query still has no plan.
    @Test func aScriptThatEndsInDDLHasNoPlan() async throws {
        let c = try Self.grader(fresh: false)
        let run = try await c.perform { c in try ScriptRunner.tryRun(c, "SELECT 1; CREATE TABLE without_plan (id int)") }
        #expect(run.error == nil && run.plan == nil && run.planError == nil)
    }

    /// The open experiments that measure the effect of a COMMIT run with the script's transaction.
    @Test func openExperimentsRunAsWritten() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let chapter = try #require(guide.chapters.first { $0.id == "c22" })
        let exercise = try #require(chapter.exercises.first { $0.id == "c22-e20" })
        #expect(exercise.controlsTransaction)
        let c = try Self.grader(fresh: true)
        let run = try await c.perform { c in
            try ScriptRunner.run(c, exercise.solution, searchPath: Self.searchPath(forChapter: chapter.id), timeoutMs: 20_000)
        }
        #expect(run.error == nil, "\(run.error?.message ?? "")")
        let bytes = run.statements.compactMap { st in st.result.flatMap { $0.rows.first?.count == 3 ? Int($0.rows[0][1] ?? "") : nil } }
        #expect(bytes.count == 2 && bytes[0] > bytes[1], "the checkpoint must cost WAL: \(bytes)")
    }

    @Test func errorsCarrySQLStateAndPosition() async throws {
        let c = try Self.shared.connect("teste")
        let run = try await c.perform { c in try ScriptRunner.run(c, "SELECT 1;\nSELECT nothing FROM products;") }
        #expect(run.error?.code == "42703")
        #expect(run.error?.position != nil)
        #expect(run.errorStatement?.start == 10)
    }

    @Test func cancelInterruptsALongQuery() async throws {
        let c = try Self.shared.connect("teste")
        async let run = c.perform { c in try ScriptRunner.run(c, "SELECT pg_sleep(30)") }
        try await Task.sleep(for: .milliseconds(300))
        c.cancel()
        #expect(try await run.error?.code == PGError.canceledCode)
    }

    @Test(arguments: AppLanguage.allCases) func playgroundSolutionsPassEveryTest(_ lang: AppLanguage) async throws {
        let book = try ExerciseBook.load(from: ResourceLocator.content(lang))
        var c = try Self.grader(fresh: true)
        var failures: [String] = []
        for ex in book.exercises {
            for i in ex.tests.indices {
                if ex.tests[i].check == .plan { c = try Self.grader(fresh: true) }
                let r = try await c.perform { c in try PlaygroundGrader.run(c, exercise: ex, testIndex: i, code: ex.solution, language: lang) }
                if !r.passed { failures.append("\(ex.id) #\(i + 1) \(ex.tests[i].name): \(r.reason)") }
            }
        }
        #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
    }

    @Test(arguments: AppLanguage.allCases) func playgroundStartersDoNotPass(_ lang: AppLanguage) async throws {
        let book = try ExerciseBook.load(from: ResourceLocator.content(lang))
        let c = try Self.grader(fresh: true)
        var solvedByStarter: [String] = []
        for ex in book.exercises {
            var all = true
            for i in ex.tests.indices {
                let r = try await c.perform { c in try PlaygroundGrader.run(c, exercise: ex, testIndex: i, code: ex.starter, language: lang) }
                all = all && r.passed
            }
            if all { solvedByStarter.append(ex.id) }
        }
        #expect(solvedByStarter.isEmpty, "\(solvedByStarter)")
    }

    @Test(arguments: AppLanguage.allCases) func guideSolutionsPassTheirChecks(_ lang: AppLanguage) async throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let checks = guide.chapters.flatMap { ch in
            ch.exercises.filter { $0.check != .none }.map { (ex: $0, searchPath: Self.searchPath(forChapter: ch.id)) }
        }
        func grade(_ c: PGConnection, _ item: (ex: GuideExercise, searchPath: String)) async throws -> String? {
            let v = try await c.perform { c in try GuideGrader.check(c, item.ex, code: item.ex.solution, searchPath: item.searchPath, language: lang) }
            return v.ok ? nil : "\(item.ex.id) [\(item.ex.check.rawValue)]: \(v.reason)"
        }
        // A single connection, as in the app. In parallel on the same copy, two exercises that
        // write to the same rows in different orders (c03-e14 and c03-e19) deadlock now and then.
        let c = try Self.grader(fresh: true)
        var failures: [String] = []
        for item in checks where item.ex.check != .plan {
            if let f = try await grade(c, item) { failures.append(f) }
        }
        for item in checks where item.ex.check == .plan {
            if let f = try await grade(try Self.grader(fresh: true), item) { failures.append(f) }
        }
        #expect(failures.isEmpty, "\(failures.count) failures:\n\(failures.sorted().joined(separator: "\n"))")
    }
}
