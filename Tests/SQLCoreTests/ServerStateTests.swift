import Foundation
import Testing
@testable import SQLCore

/// What a script writes to the server, rather than to the database, goes away with its copy and
/// with "Reset the store Database…".
extension DatabaseTests {
    private static func state() throws -> ServerState { try ServerState(shared.server.administrator()) }

    private static let course: ServerState = {
        try! shared.reset()
        return try! state()
    }()

    private static func rows(_ sql: String) throws -> [[String?]] { try shared.server.administrator().execNow(sql).result.rows }

    @Test(arguments: [
        ("ALTER ROLE postgres SET work_mem = '64kB'", ServerState.Kind.setting),
        ("ALTER ROLE ALL SET search_path = 'c05', public", .setting),
        ("ALTER DATABASE store SET enable_hashjoin = off", .setting),
        ("ALTER ROLE postgres IN DATABASE store SET app.tema = 'a''b'", .setting),
        ("ALTER ROLE postgres SET session_preload_libraries = 'nada'", .setting),
        ("ALTER ROLE postgres SET default_transaction_read_only = on", .setting),
        ("ALTER SYSTEM SET random_page_cost = 1.5", .setting),
        ("CREATE ROLE leftover LOGIN; GRANT CONNECT ON DATABASE store_template TO leftover; GRANT SET ON PARAMETER log_statement TO leftover", .role),
        ("CREATE ROLE leftover; CREATE TABLE da_leftover (id int); ALTER TABLE da_leftover OWNER TO leftover", .role),
        ("CREATE ROLE leftover; GRANT pg_read_all_data TO leftover WITH ADMIN OPTION", .role),
        ("REVOKE CONNECT ON DATABASE store_template FROM PUBLIC", .privilege),
        ("ALTER ROLE postgres CONNECTION LIMIT 90 VALID UNTIL '2040-01-01'", .role),
        ("ALTER ROLE postgres NOLOGIN", .role),
        ("COMMENT ON ROLE postgres IS 'eu'", .role),
        ("CREATE DATABASE outra", .database),
        ("ALTER DATABASE store_template RENAME TO outra", .database),
        ("CREATE DATABASE outra IS_TEMPLATE true", .database),
        ("ALTER DATABASE store_template CONNECTION LIMIT 3", .database),
        ("SET allow_in_place_tablespaces = on; CREATE TABLESPACE disco LOCATION ''; CREATE TABLE in_disk (id int) TABLESPACE disco", .tablespace),
        ("ALTER TABLESPACE pg_default SET (random_page_cost = 1.2)", .tablespace),
        ("SELECT pg_create_physical_replication_slot('vaga')", .slot),
        ("SELECT pg_replication_origin_create('origem')", .slot),
    ])
    func aCopyAndAResetUndoWhatLivesInTheServer(_ sql: String, _ kind: ServerState.Kind) async throws {
        let course = Self.course
        let c = try Self.grader(fresh: true)
        let run = try await c.perform { c in try ScriptRunner.run(c, sql, mode: .raw) }
        #expect(run.error == nil)
        #expect(run.serverChanges.contains(kind), "\(run.serverChanges)")
        // Reading the state already gives LOGIN back: without it not even the app could get in.
        if !sql.contains("NOLOGIN") { #expect(try Self.state() != course) }
        try Self.shared.renewGradingCopy(restoring: course)
        #expect(try Self.state() == course, "the copy left something behind")

        let own = try Self.shared.connect("teste")
        #expect(try await own.perform { c in try ScriptRunner.run(c, sql, mode: .raw).error } == nil)
        try Self.shared.reset()
        let left = try Self.state()
        #expect(left == course, "o restaurar deixou sobra")
        #expect(try await Self.shared.connect("teste").perform { c in try c.execNow("SELECT count(*) FROM products").result.rows.first?.first ?? nil } != nil)
    }

    /// The subscription lives in its database and blocks DROP DATABASE.
    @Test func aSubscriptionDoesNotHoldTheCopy() async throws {
        let course = Self.course
        let c = try Self.grader(fresh: true)
        let run = try await c.perform { c in
            try ScriptRunner.run(c, "CREATE SUBSCRIPTION leitora CONNECTION 'dbname=nenhum' PUBLICATION p WITH (connect = false)", mode: .raw)
        }
        #expect(run.error == nil)
        try Self.shared.renewGradingCopy(restoring: course)
        #expect(try Self.rows("SELECT 1 FROM pg_subscription").isEmpty)
        #expect(try Self.state() == course)
    }

    /// The reset also removes what was left of an old run that nobody was watching.
    @Test func gradingIgnoresTheParametersTheStudentSaved() async throws {
        defer { _ = try? Self.shared.reset() }
        let admin = try Self.shared.server.administrator()
        for sql in ["ALTER ROLE postgres SET enable_hashjoin = off", "ALTER ROLE ALL SET work_mem = '64kB'", "ALTER SYSTEM SET random_page_cost = 9", "SELECT pg_reload_conf()"] { try admin.execNow(sql) }
        let c = try Self.shared.connectToGrade("teste")
        let seen = try await c.perform { c in try c.execNow("SELECT current_setting('enable_hashjoin'), current_setting('work_mem'), current_setting('random_page_cost')").result.rows }
        try Self.shared.reset()
        let plain = try await Self.grader(fresh: false).perform { c in try c.execNow("SELECT current_setting('enable_hashjoin'), current_setting('work_mem'), current_setting('random_page_cost')").result.rows }
        #expect(seen == plain && seen.first?.first == "on")
    }

    // MARK: The imitated COMMIT

    /// What only a real COMMIT shows asks for the copy, and there the answer is the server's.
    @Test(arguments: [
        ("CREATE TABLE t (id int); BEGIN; INSERT INTO t VALUES (1); COMMIT; BEGIN; INSERT INTO t VALUES (2); COMMIT; SELECT count(DISTINCT xmin::text) FROM t", CommitGap.identity, "2"),
        ("CREATE TABLE t AS SELECT now() AS h; BEGIN; INSERT INTO t SELECT now(); COMMIT; SELECT count(DISTINCT h) FROM t", .identity, "2"),
        ("BEGIN; CREATE TEMP TABLE passageira ON COMMIT DROP AS SELECT 1; COMMIT; SELECT to_regclass('passageira') IS NULL", .temporaryTable, "t"),
        ("CREATE TEMP TABLE empty (id int) ON COMMIT DELETE ROWS; BEGIN; INSERT INTO empty VALUES (1); COMMIT; SELECT count(*) FROM empty", .temporaryTable, "0"),
        ("BEGIN; UPDATE products SET stock = stock WHERE id = 1; DECLARE cur CURSOR FOR SELECT 1; COMMIT; SELECT count(*) FROM pg_cursors", .cursor, "0"),
        ("BEGIN; UPDATE products SET stock = stock WHERE id = 1; SELECT pg_advisory_xact_lock(77); COMMIT; SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND locktype = 'advisory'", .locks, "0"),
    ])
    func whatTheImitatedCommitCannotShowRunsInTheCopy(_ sql: String, _ gap: CommitGap, _ answer: String) async throws {
        let own = try Self.shared.connect("teste")
        let run = try await own.perform { c in try ScriptRunner.run(c, sql, mode: .rollback, nestsTx: true) }
        #expect(run.error == nil || gap == .cursor || gap == .temporaryTable)
        #expect(run.commitGaps.contains(gap) && run.needsRealCommit, "\(run.commitGaps)")
        let copy = try Self.grader(fresh: true)
        let real = try await copy.perform { c in try ScriptRunner.run(c, sql, mode: .raw) }
        #expect(real.error == nil && real.commitGaps.isEmpty)
        #expect(real.statements.last?.result?.rows.last?.first == answer)
        try Self.shared.renewGradingCopy()
    }

    @Test(arguments: [
        "BEGIN; UPDATE products SET stock = stock - 1 WHERE id = 1; COMMIT; SELECT stock FROM products WHERE id = 1",
        "BEGIN; UPDATE categories SET name = 'x' WHERE id = 1; SAVEPOINT a; ROLLBACK TO a; COMMIT;",
        "BEGIN; SELECT now(); COMMIT; SELECT now()",
        "SELECT xmin FROM products LIMIT 1",
    ])
    func anOrdinaryCommitSaysNothing(_ sql: String) async throws {
        let own = try Self.shared.connect("teste")
        let run = try await own.perform { c in try ScriptRunner.run(c, sql, mode: .rollback, nestsTx: true) }
        #expect(run.error == nil && run.commitGaps.isEmpty, "\(run.commitGaps)")
    }
}
