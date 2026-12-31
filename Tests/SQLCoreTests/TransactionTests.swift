import Foundation
import LearnCore
import Testing
@testable import SQLCore

/// The learner's transactions inside the one the app rolls back: the same script has to give the
/// same on a raw connection and in the app, command by command. The reading follows the PostgreSQL
/// 18 grammar (`TransactionStmt`, in gram.y).
struct TransactionCommandTests {
    @Test(arguments: [
        ("BEGIN", TransactionCommand.begin(TransactionModes())),
        ("begin work", .begin(TransactionModes())),
        ("Begin /* a /* b */ c */ Transaction -- fim", .begin(TransactionModes())),
        ("BEGIN ISOLATION LEVEL SERIALIZABLE", .begin(TransactionModes(level: .serializable))),
        ("BEGIN TRANSACTION ISOLATION\nLEVEL -- qual?\n repeatable read, READ ONLY", .begin(TransactionModes(level: .repeatableRead, readOnly: true))),
        ("BEGIN READ WRITE NOT DEFERRABLE", .begin(TransactionModes(readOnly: false, deferrable: false))),
        ("START TRANSACTION", .begin(TransactionModes())),
        ("START/**/TRANSACTION ISOLATION LEVEL READ UNCOMMITTED", .begin(TransactionModes(level: .readUncommitted))),
        ("START TRANSACTION ISOLATION LEVEL SERIALIZABLE READ ONLY, DEFERRABLE", .begin(TransactionModes(level: .serializable, readOnly: true, deferrable: true))),
        ("COMMIT", .commit(chain: false)), ("COMMIT WORK AND NO CHAIN", .commit(chain: false)), ("commit transaction and chain", .commit(chain: true)),
        ("END", .commit(chain: false)), ("END TRANSACTION", .commit(chain: false)), ("END WORK AND CHAIN", .commit(chain: true)),
        ("ROLLBACK", .rollback(chain: false)), ("ROLLBACK WORK AND CHAIN", .rollback(chain: true)), ("ROLLBACK AND NO CHAIN", .rollback(chain: false)),
        ("ABORT", .rollback(chain: false)), ("ABORT TRANSACTION AND CHAIN", .rollback(chain: true)),
        ("SAVEPOINT s", .savepoint("s")), ("SAVEPOINT \"Meu Ponto\"", .savepoint("\"Meu Ponto\"")), ("SAVEPOINT savepoint", .savepoint("savepoint")),
        ("ROLLBACK TO s", .rollbackTo("s")), ("ROLLBACK TO SAVEPOINT S", .rollbackTo("s")), ("ROLLBACK /* volta */ TO \"s\"", .rollbackTo("s")),
        ("ROLLBACK WORK TO s", .rollbackTo("s")), ("ROLLBACK TRANSACTION TO SAVEPOINT s", .rollbackTo("s")), ("ROLLBACK TO savepoint", .rollbackTo("savepoint")),
        ("RELEASE s", .release("s")), ("RELEASE SAVEPOINT s", .release("s")),
        ("PREPARE TRANSACTION 'x'", .prepare), ("COMMIT PREPARED 'x'", .finishPrepared), ("ROLLBACK PREPARED 'x'", .finishPrepared),
        ("SET TRANSACTION READ ONLY", .setTransaction(TransactionModes(readOnly: true))),
        ("SET LOCAL TRANSACTION ISOLATION LEVEL SERIALIZABLE", .setTransaction(TransactionModes(level: .serializable))),
    ]) func theWholeGrammarIsRead(_ text: String, _ command: TransactionCommand) {
        #expect(TransactionCommand(text) == command)
    }

    /// They go to the server as they came, and the server is the one that raises the syntax error.
    @Test(arguments: ["BEGIN ISOLATION SERIALIZABLE", "BEGIN, READ ONLY", "BEGIN READ ONLY,", "COMMIT CHAIN", "COMMIT TO s", "ROLLBACK TO", "START", "SET TRANSACTION",
                      "SET TRANSACTION SNAPSHOT '00000003-0000001B-1'", "SET SESSION CHARACTERISTICS AS TRANSACTION READ ONLY", "PREPARE q AS SELECT 1", "ENDS", "SELECT 'COMMIT'"])
    func whatIsNotInTheGrammarIsNotRead(_ text: String) {
        #expect(TransactionCommand(text) == nil && !SQLText.isTxControl(text))
    }

    @Test func aCommentHidesNothing() {
        #expect(SQLText.split("/* a /* b */ c */ ROLLBACK; -- fim\nCOMMIT").map(\.text) == ["ROLLBACK", "COMMIT"])
        #expect(SQLText.split("/* é /* b */ c */ ROLLBACK;").first?.start == 18)
        #expect(SQLText.needsNoTx("CREATE INDEX /* sem travar */ CONCURRENTLY ON t (a)"))
        #expect(!SQLText.needsNoTx("CREATE INDEX ON t (a) -- CONCURRENTLY"))
    }

    /// The lab asks this before reading a row from inside the session.
    @Test func theLabFollowsTheSession() {
        var trace = TransactionTrace()
        trace.follow("START /* x */ TRANSACTION ISOLATION LEVEL REPEATABLE READ; SHOW work_mem;")
        #expect(trace.isOpen && trace.isolation == .repeatableRead && !trace.hasSnapshot)
        trace.follow("SELECT 1; ROLLBACK TRANSACTION TO s;")
        #expect(trace.isOpen && trace.hasSnapshot)
        trace.follow("COMMIT AND CHAIN")
        #expect(trace.isOpen && trace.isolation == .repeatableRead && !trace.hasSnapshot)
        trace.follow("ABORT WORK")
        #expect(trace == TransactionTrace())
    }
}

extension DatabaseTests {
    private static let table = "tx_proof"
    private static let fill = "DROP TABLE IF EXISTS \(table); CREATE TABLE \(table) (id int PRIMARY KEY, v int); INSERT INTO \(table) VALUES (1, 10), (2, 20)"
    /// What the script left behind: the rows, the modes of the current transaction, what a SET
    /// changed, and whether one is open.
    private static let state = """
        SELECT id, v FROM \(table) ORDER BY id; SHOW transaction_isolation; SHOW transaction_read_only; SHOW work_mem; SHOW role;
        SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND mode = 'SIReadLock'; COMMIT;
        """

    /// Each command with what it answered: the tag and the rows, or the error.
    private static func answers(_ run: ScriptRun) -> [String] {
        run.statements.map { "\($0.sql) → " + ($0.error.map { "\($0.code ?? "") \($0.message)" } ?? "\($0.command) \($0.result?.rows ?? [])") } + run.notices
    }

    /// On a raw connection, with nothing from the app in between.
    private static func raw(_ c: PGConnection, _ script: String, continues: Bool) -> [String] {
        var out: [String] = [], notices: [String] = []
        for statement in SQLText.split(script) {
            do {
                let (result, said) = try c.execNow(statement.text)
                out.append("\(statement.text) → \(result.command) \(result.rows)")
                notices += said
            } catch let e as PGError {
                out.append("\(statement.text) → \(e.code ?? "") \(e.message)")
                if !continues { break }
            } catch { break }
        }
        return out + notices
    }

    private static let up = "UPDATE tx_proof SET v = v + 1 WHERE id = 1;", other = "UPDATE tx_proof SET v = v + 5 WHERE id = 2;"

    static let transactionScripts = [
        "BEGIN; \(up) COMMIT;", "BEGIN WORK; \(up) COMMIT WORK;", "begin transaction; \(up) end;", "START TRANSACTION; \(up) END TRANSACTION AND NO CHAIN;",
        "BEGIN; \(up) ROLLBACK;", "BEGIN; \(up) ABORT;", "BEGIN; \(up) ABORT WORK; \(other)", "BEGIN; \(up) /* a /* b */ */ ROLLBACK /* c */ TRANSACTION; \(other)",
        "\(up) BEGIN; \(other) ROLLBACK; BEGIN; \(up) COMMIT; BEGIN; \(other) ABORT;",
        // BEGIN's modes.
        "BEGIN ISOLATION LEVEL SERIALIZABLE; SHOW transaction_isolation; SELECT * FROM tx_proof; \(state)",
        "BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY; SHOW transaction_isolation; SHOW transaction_read_only; COMMIT; \(up)",
        "START TRANSACTION ISOLATION /* qual */ LEVEL -- este\n SERIALIZABLE READ ONLY, DEFERRABLE; SHOW transaction_deferrable; SELECT 1; COMMIT; \(up)",
        "BEGIN ISOLATION LEVEL READ UNCOMMITTED; SHOW transaction_isolation; \(up) COMMIT;",
        "SELECT * FROM tx_proof; BEGIN ISOLATION LEVEL SERIALIZABLE; SELECT v FROM tx_proof WHERE id = 1; \(state)",
        "BEGIN; SELECT 1; COMMIT; BEGIN ISOLATION LEVEL REPEATABLE READ; SHOW transaction_isolation; \(up) COMMIT;",
        "BEGIN ISOLATION LEVEL SERIALIZABLE; \(up) ROLLBACK; BEGIN; SHOW transaction_isolation; COMMIT; START TRANSACTION ISOLATION LEVEL REPEATABLE READ; SHOW transaction_isolation; END;",
        "BEGIN; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE; SHOW transaction_isolation; \(up) COMMIT;",
        "BEGIN; SET LOCAL TRANSACTION ISOLATION LEVEL REPEATABLE READ; SHOW transaction_isolation; COMMIT;",
        "BEGIN; SELECT 1; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;", "BEGIN; SAVEPOINT s; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;",
        "BEGIN; BEGIN ISOLATION LEVEL SERIALIZABLE; SHOW transaction_isolation; COMMIT;", "BEGIN; SELECT 1; START TRANSACTION ISOLATION LEVEL SERIALIZABLE;",
        "SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ; BEGIN; SHOW transaction_isolation; COMMIT;",
        // Read only, also after something has been written.
        "BEGIN READ ONLY; SELECT 1; COMMIT; \(up)", "BEGIN READ ONLY; \(up)", "\(up) BEGIN READ ONLY; SHOW transaction_read_only; COMMIT; \(other)",
        "\(up) START TRANSACTION READ ONLY; \(other)", "\(up) BEGIN; \(other) SET TRANSACTION READ ONLY; SHOW transaction_read_only; COMMIT; \(up)",
        "BEGIN; \(up) SET TRANSACTION READ ONLY; SELECT 1; COMMIT; \(other)", "\(up) BEGIN READ ONLY; SET TRANSACTION READ WRITE; \(other) COMMIT;",
        "\(up) BEGIN READ ONLY; SELECT 1; SET TRANSACTION READ WRITE;", "\(up) BEGIN READ ONLY; COMMIT AND CHAIN; \(other)",
        // Savepoints.
        "BEGIN; \(up) SAVEPOINT s; \(other) ROLLBACK TRANSACTION TO SAVEPOINT s; \(up) COMMIT;", "BEGIN; \(up) SAVEPOINT s; \(other) ROLLBACK WORK TO s; COMMIT;",
        "BEGIN; \(up) SAVEPOINT s; \(other) ROLLBACK /* volta */ TO s; COMMIT;", "BEGIN; SAVEPOINT \"Meu\"; \(up) rollback to savepoint \"Meu\"; \(other) COMMIT;",
        "BEGIN; SAVEPOINT savepoint; \(up) ROLLBACK TO savepoint; COMMIT;", "BEGIN; SAVEPOINT s; \(up) RELEASE s; ROLLBACK TO s;", "BEGIN; SAVEPOINT a; \(up) SAVEPOINT b; RELEASE SAVEPOINT a; \(other) COMMIT;",
        "\(up) BEGIN; SAVEPOINT s; \(other) COMMIT; BEGIN; ROLLBACK TO s;", "BEGIN; SAVEPOINT s; \(up) SAVEPOINT s; \(other) ROLLBACK TO s; RELEASE s; ROLLBACK TO s; COMMIT;",
        "BEGIN; \(up) SAVEPOINT s; \(other) ROLLBACK TO s; ROLLBACK;", "BEGIN; ROLLBACK TO nada;",
        // AND CHAIN.
        "BEGIN; \(up) COMMIT AND CHAIN; \(other) ROLLBACK;", "BEGIN; \(up) COMMIT WORK AND CHAIN; \(other) COMMIT;", "BEGIN; \(up) ROLLBACK AND CHAIN; \(other) COMMIT;",
        "BEGIN; \(up) END AND CHAIN; \(other)", "BEGIN; \(up) ABORT TRANSACTION AND CHAIN; \(other) ROLLBACK; \(up)", "BEGIN; \(up) COMMIT AND CHAIN; \(other) COMMIT AND CHAIN; \(up) ROLLBACK AND CHAIN; \(other) COMMIT;",
        "BEGIN ISOLATION LEVEL SERIALIZABLE; \(up) COMMIT AND CHAIN; SHOW transaction_isolation; ROLLBACK;", "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT 1; COMMIT AND CHAIN; SHOW transaction_isolation; \(up) COMMIT;",
        "BEGIN; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE; \(up) COMMIT AND CHAIN; SHOW transaction_isolation; COMMIT;",
        "COMMIT AND CHAIN;", "ROLLBACK AND CHAIN;", "\(up) END AND CHAIN;",
        // Without an open transaction, and with one too many.
        "COMMIT; ROLLBACK; END; ABORT;", "BEGIN; START TRANSACTION; \(up) COMMIT; COMMIT;",
        // What only lasts until COMMIT, and what stays in the session.
        "BEGIN; SET LOCAL work_mem = '1MB'; SHOW work_mem; COMMIT;", "BEGIN; SET LOCAL work_mem = '1MB'; \(up) COMMIT;", "BEGIN; SET work_mem = '2MB'; \(up) COMMIT; BEGIN; SET LOCAL work_mem = '1MB'; \(other) COMMIT;",
        "BEGIN; SET work_mem = '2MB'; COMMIT;", "BEGIN; SET work_mem = '2MB'; ROLLBACK;", "BEGIN; \(up) SET LOCAL work_mem = '1MB'; SET work_mem = '3MB'; COMMIT;",
        "BEGIN; SET LOCAL ROLE pg_read_all_data; SHOW role; COMMIT; \(up)",
        // The two phases, turned off on this server, and what isn't in the grammar.
        "BEGIN; \(up) PREPARE TRANSACTION 'x';", "BEGIN; \(up) COMMIT PREPARED 'x';", "BEGIN; ROLLBACK PREPARED 'x';",
        "BEGIN; \(up) COMMIT TO s;", "BEGIN ISOLATION SERIALIZABLE;", "BEGIN; ROLLBACK CHAIN;",
    ]

    /// After an error, only ROLLBACK (or going back to a savepoint) takes the transaction out of
    /// the failed state, and COMMIT answers ROLLBACK.
    static let brokenScripts = [
        "BEGIN; \(up) SELECT 1/0; \(other) COMMIT; \(other)", "BEGIN; \(up) SELECT 1/0; ROLLBACK; \(other)", "BEGIN; \(up) SAVEPOINT s; SELECT 1/0; ROLLBACK WORK TO s; \(other) COMMIT;",
        "BEGIN; SELECT 1/0; BEGIN; SAVEPOINT a; COMMIT AND CHAIN; \(up) COMMIT;", "\(up) BEGIN; \(other) SELECT 1/0; END; \(up)", "\(up) BEGIN; \(other) SELECT 1/0; ABORT AND CHAIN; \(up) COMMIT;",
        "\(up) BEGIN; SELECT 1/0; PREPARE TRANSACTION 'x'; \(other)", "BEGIN; \(up) PREPARE TRANSACTION 'x'; BEGIN; \(other) COMMIT;",
        "\(up) BEGIN READ ONLY; \(other) ROLLBACK; \(other)", "BEGIN; \(up) SET TRANSACTION ISOLATION LEVEL SERIALIZABLE; ROLLBACK; BEGIN ISOLATION LEVEL SERIALIZABLE; SHOW transaction_isolation; COMMIT;",
    ]

    @Test func aScriptAnswersInTheAppAsOnABareConnection() async throws {
        let c = try Self.grader(fresh: true)
        try await c.exec(Self.fill)
        _ = try await c.perform { c in try ScriptRunner.run(c, "SELECT 1", alwaysUndo: true) }
        var levels: [String] = []
        // The check is the same at both ends: the table rows, the modes, the parameters and whether
        // one was left open.
        for (scripts, continues) in [(Self.transactionScripts, false), (Self.brokenScripts, true)] {
            for script in scripts {
                let whole = script + "\n" + Self.state
                let bare = try Self.shared.connect("crua", database: StoreDatabase.gradingName)
                let expected = try await bare.perform { bare in
                    let out = Self.raw(bare, whole, continues: continues)
                    _ = try? bare.execNow("ROLLBACK")
                    try bare.execNow("DISCARD ALL")
                    try bare.execNow(Self.fill)
                    return out
                }
                let before = try await c.perform { try Self.settings($0) }
                let run = try await c.perform { c in try ScriptRunner.run(c, whole, alwaysUndo: true, continueOnError: continues) }
                // After writing at another level, the app's transaction doesn't go back to READ
                // COMMITTED, and the app says so.
                let stuck = script.contains(/SERIALIZABLE|REPEATABLE|UNCOMMITTED/) && !run.unmetModes.isEmpty
                func seen(_ all: [String]) -> [String] { stuck ? all.filter { !$0.hasPrefix("SHOW transaction_isolation →") && !$0.contains("SIReadLock") } : all }
                #expect(seen(Self.answers(run)) == seen(expected), "\(script)")
                #expect(run.unmetModes == (stuck ? ["ISOLATION LEVEL READ COMMITTED"] : []), "\(script)")
                if stuck { levels.append(script) }
                let left = try await c.exec("SELECT v FROM \(Self.table) ORDER BY id").rows
                #expect(left == [["10"], ["20"]], "gravou: \(script)")
                let after = try await c.perform { try Self.settings($0) }
                #expect(after == before, "left the session changed: \(script)")
            }
        }
        #expect(levels.count == 6, "\(levels.joined(separator: "\n"))")
        try await c.exec("DROP TABLE \(Self.table)")
    }

    private static func settings(_ c: PGConnection) throws -> [[String?]] {
        try c.execNow("SELECT name, setting FROM pg_settings WHERE source = 'session' AND name NOT LIKE 'transaction%' UNION ALL SELECT 'role', current_setting('role') ORDER BY 1").result.rows
    }

    /// After a write the level of the app's transaction can't change anymore: the rest of the
    /// script applies, and the screen says what had no effect. The copy runs the same script as
    /// written.
    @Test(arguments: [
        ("CREATE TABLE new_one (a int); BEGIN ISOLATION LEVEL SERIALIZABLE; SELECT 1; COMMIT;", ["ISOLATION LEVEL SERIALIZABLE"]),
        ("CREATE TABLE new_one (a int); BEGIN; SET TRANSACTION ISOLATION LEVEL REPEATABLE READ; SELECT 1; COMMIT;", ["ISOLATION LEVEL REPEATABLE READ"]),
        ("BEGIN ISOLATION LEVEL SERIALIZABLE; CREATE TABLE nova (a int); COMMIT; BEGIN; SHOW transaction_isolation; COMMIT;", ["ISOLATION LEVEL READ COMMITTED"]),
        ("CREATE TABLE new_one (a int); BEGIN; SELECT 1; COMMIT;", []),
    ]) func aLevelThatCannotHoldIsSaid(_ script: String, _ unmet: [String]) async throws {
        let c = try Self.grader(fresh: false)
        let run = try await c.perform { c in try ScriptRunner.run(c, script, nestsTx: true) }
        #expect(run.error == nil && run.unmetModes == unmet, "\(run.error?.message ?? "")")
        #expect(try await c.exec("SELECT to_regclass('new_one')").rows == [[nil]])
    }

    /// The level the answer asks for at the start also applies when the scenario writes before it.
    @Test func theScenarioRunsAtTheLevelTheAnswerAsksFor() async throws {
        let c = try Self.grader(fresh: false)
        for start in ["BEGIN ISOLATION LEVEL SERIALIZABLE;", "START TRANSACTION; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;", "SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;"] {
            let run = try await c.perform { c in
                try ScriptRunner.run(c, start + " SHOW transaction_isolation;", setup: "CREATE TABLE nova (a int)", nestsTx: true)
            }
            #expect(run.error == nil && run.unmetModes.isEmpty && run.last?.rows == [["serializable"]], "\(start) \(run.error?.message ?? "")")
        }
    }

    /// The editor in "Commit (COMMIT)": a BEGIN without COMMIT is rolled back, and that is only
    /// said when there was something to lose.
    @Test(arguments: [
        ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1;", true), ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; COMMIT AND CHAIN; UPDATE products SET stock = 8 WHERE id = 1;", true),
        ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; SELECT 1/0;", true), ("BEGIN; SELECT 1;", false), ("BEGIN; SELECT 1/0;", false),
        ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; COMMIT;", false), ("BEGIN; UPDATE products SET stock = 7 WHERE id = 1; COMMIT AND CHAIN;", false),
        ("UPDATE products SET stock = 7 WHERE id = 1;", false),
    ]) func anOpenTransactionIsSaid(_ script: String, _ open: Bool) async throws {
        let c = try Self.grader(fresh: true)
        let run = try await c.perform { c in try ScriptRunner.run(c, script, mode: .commit) }
        #expect(run.leftOpen == open)
        let seven = try await c.exec(Self.stockIsSeven).rows == [["t"]]
        #expect(seven == (script.contains("COMMIT") || !script.contains("BEGIN")))
        try Self.shared.renewGradingCopy()
    }

    /// The form the chapter itself teaches, and the others in the grammar, are valid in the
    /// SERIALIZABLE exercises.
    @Test(arguments: AppLanguage.allCases) func theLevelInTheBeginAnswersTheExercise(_ lang: AppLanguage) async throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let locks = "SELECT locktype, relation::regclass::text AS relation FROM pg_locks WHERE pid = pg_backend_pid() AND mode = 'SIReadLock';"
        let duty = "SELECT * FROM on_call_shifts WHERE doctor = 'Caio'; \(locks)", off = "SET LOCAL enable_seqscan = off;"
        let range = "SELECT v FROM records WHERE id BETWEEN 1000 AND 1002; \(locks)"
        let debit = { (id: Int) in "UPDATE accounts SET balance = balance - 100 WHERE id = \(id);" }
        let accepted: [(String, String)] = [
            ("c18-e14", "BEGIN ISOLATION LEVEL SERIALIZABLE; \(off) \(duty) COMMIT;"), ("c18-e14", "\(off) BEGIN ISOLATION LEVEL SERIALIZABLE; \(duty) COMMIT;"),
            ("c18-e14", "SELECT * FROM on_call_shifts; START TRANSACTION ISOLATION LEVEL SERIALIZABLE; \(off) \(duty)"), ("c18-e14", "BEGIN; SET TRANSACTION ISOLATION LEVEL SERIALIZABLE; \(off) \(duty) END;"),
            ("c20-e11", "BEGIN ISOLATION LEVEL SERIALIZABLE; \(range) COMMIT;"), ("c20-e11", "begin /* o mais forte */ transaction isolation level serializable, read write; \(range) ROLLBACK;"),
        ] + ["ROLLBACK TRANSACTION TO SAVEPOINT s;", "ROLLBACK WORK TO s;", "ROLLBACK /* volta */ TO s;"].map {
            ("c18-e2", "BEGIN; \(debit(1)) SAVEPOINT s; \(debit(2)) \($0) \(debit(3)) SELECT id, balance FROM accounts; COMMIT;")
        }
        for (id, code) in accepted {
            let chapter = String(id.prefix(3))
            let ex = try #require(guide.chapters.first { $0.id == chapter }?.exercises.first { $0.id == id })
            let c = try Self.grader(fresh: false)
            let v = try await c.perform { c in try GuideGrader.check(c, ex, code: code, searchPath: Self.searchPath(forChapter: chapter), language: lang) }
            #expect(v.ok, "\(id): \(code)\n\(v.reason)")
        }
    }

    /// Putting the solution between BEGIN and COMMIT doesn't make it wrong: what the transaction
    /// held, such as a lock or a SET LOCAL, the grader still needs to see.
    @Test func aSolutionInItsOwnTransactionIsStillRight() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let answers = guide.chapters.flatMap { chapter in
            chapter.exercises.filter { ex in
                ex.check != .none && ex.check != .error && !SQLText.split(ex.solution).contains { SQLText.isTxControl($0.text) || SQLText.needsNoTx($0.text) }
            }.map { (ex: $0, searchPath: Self.searchPath(forChapter: chapter.id)) }
        }
        var failures: [String] = []
        func grade(_ item: (ex: GuideExercise, searchPath: String), on c: PGConnection) async throws {
            let v = try await c.perform { c in
                try GuideGrader.check(c, item.ex, code: "BEGIN;\n\(item.ex.solution)\n;COMMIT;", searchPath: item.searchPath, language: .pt)
            }
            if !v.ok { failures.append("\(item.ex.id) [\(item.ex.check.rawValue)]: \(v.reason)") }
        }
        let shared = try Self.grader(fresh: true)
        for item in answers where item.ex.check != .plan { try await grade(item, on: shared) }
        for item in answers where item.ex.check == .plan { try await grade(item, on: Self.grader(fresh: true)) }
        #expect(failures.isEmpty, "\(failures.count) failures:\n\(failures.joined(separator: "\n"))")
    }

    /// What the check reports doesn't belong to the answer.
    @Test func theGraderKeepsItsNoticesToItself() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        func verdict(_ id: String, _ code: String?) async throws -> GuideVerdict {
            let chapter = String(id.prefix(3))
            let ex = try #require(guide.chapters.first { $0.id == chapter }?.exercises.first { $0.id == id })
            let c = try Self.grader(fresh: true)
            return try await c.perform { c in try GuideGrader.check(c, ex, code: code ?? ex.solution, searchPath: Self.searchPath(forChapter: chapter), language: .pt) }
        }
        let lock = try await verdict("c20-e7", "SELECT pg_advisory_lock(1001, 42); SELECT classid, objid, objsubid FROM pg_locks WHERE locktype = 'advisory' AND pid = pg_backend_pid();")
        #expect(!lock.ok && lock.user?.notices == [], "\(lock.user?.notices ?? [])")
        let migration = try await verdict("c28-e19", nil)
        #expect(migration.ok && migration.user?.notices == [], "\(migration.reason) \(migration.user?.notices ?? [])")
        let own = try await verdict("c17-e1", "DO $$ BEGIN RAISE NOTICE 'meu'; END $$; DROP TABLE IF EXISTS access_log;")
        #expect(own.user?.notices.contains("NOTICE:  meu") == true)
        let partitions = try await verdict("c17-e1", nil)
        #expect(partitions.ok && partitions.user?.last?.rows.map { $0[0] } == ["access_log", "access_log_2026_01", "access_log_2026_02"])
    }
}
