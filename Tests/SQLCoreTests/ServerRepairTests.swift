import Foundation
import LearnCore
import Testing
@testable import SQLCore
@testable import SQLUI

/// The learner is a superuser on the course server. From whatever state they leave it in, the
/// course opens again and "Reset the store Database…" works. On a separate cluster, with a small
/// database: here it is broken on purpose.
extension DatabaseTests {
    struct Damage: Sendable, CustomTestStringConvertible {
        let testDescription: String
        /// What the Editor runs, in "Gravar", on the store database connection.
        var loja: [String] = []
        /// What a card runs on the copy.
        var copy: [String] = []
        /// What doesn't go through SQL: files and processes.
        var outside: (@Sendable (PostgresServer) throws -> Void)?
        /// What the course says it undid on opening.
        var rescue: StoreDatabase.Rescue?
        /// Whether what the learner wrote to the store database is still there after opening.
        var keeps = true

        init(_ name: String, loja: [String] = [], copy: [String] = [], outside: (@Sendable (PostgresServer) throws -> Void)? = nil,
             rescue: StoreDatabase.Rescue? = nil, keeps: Bool = true) {
            testDescription = name
            (self.loja, self.copy, self.outside, self.rescue, self.keeps) = (loja, copy, outside, rescue, keeps)
        }
    }

    /// Writes to a file in the data folder, as a `COPY … TO` can.
    private static func overwrite(_ setting: String, _ text: String) -> String {
        "DO $$ BEGIN EXECUTE format('COPY (SELECT %L) TO %L', '\(text)', current_setting('\(setting)')); END $$"
    }

    static let damages: [Damage] = [
        Damage("sem o banco postgres", loja: ["DROP DATABASE postgres"]),
        Damage("sem o banco postgres, por um cartão", copy: ["DROP DATABASE postgres"]),
        Damage("banco postgres com outro nome", loja: ["ALTER DATABASE postgres RENAME TO outro"]),
        Damage("banco postgres que não aceita conexões", loja: ["ALTER DATABASE postgres ALLOW_CONNECTIONS false"]),
        Damage("sem postgres nem template1", loja: ["DROP DATABASE postgres", "ALTER DATABASE template1 IS_TEMPLATE false", "DROP DATABASE template1"]),
        Damage("template1 com outro nome", loja: ["ALTER DATABASE template1 RENAME TO outro"]),
        Damage("sem template0", loja: ["ALTER DATABASE template0 IS_TEMPLATE false", "DROP DATABASE template0"]),
        Damage("sem nenhum dos três do initdb", loja: ["template0", "template1"].map { "ALTER DATABASE \($0) IS_TEMPLATE false" } + ["postgres", "template0", "template1"].map { "DROP DATABASE \($0)" }),
        Damage("template1 com sobras", outside: { try $0.connect(database: "template1").execNow("CREATE TABLE sobra (id int); DROP SCHEMA IF EXISTS outro") }),
        Damage("sem o banco store", copy: ["DROP DATABASE store WITH (FORCE)"], keeps: false),
        Damage("sem o modelo", loja: ["ALTER DATABASE store_template IS_TEMPLATE false", "DROP DATABASE store_template"], keeps: false),
        Damage("sem o modelo nem a cópia", loja: ["ALTER DATABASE store_template IS_TEMPLATE false", "DROP DATABASE store_template", "DROP DATABASE store_grading"], keeps: false),
        Damage("banco store que não aceita conexões", copy: ["ALTER DATABASE store ALLOW_CONNECTIONS false CONNECTION LIMIT 0"]),
        Damage("modelo que não aceita conexões", loja: ["ALTER DATABASE store_template ALLOW_CONNECTIONS false CONNECTION LIMIT 0"]),
        Damage("nenhum banco aceita conexões", loja: ["UPDATE pg_database SET datallowconn = false, datconnlimit = 0"]),
        Damage("banco store pela metade, depois de um DROP interrompido", copy: ["UPDATE pg_database SET datconnlimit = -2 WHERE datname = 'store'"], rescue: .store, keeps: false),
        Damage("papel do app sem LOGIN", loja: ["ALTER ROLE postgres NOLOGIN"]),
        Damage("papel do app sem superusuário", loja: ["UPDATE pg_authid SET rolsuper = false WHERE oid = 10"]),
        Damage("papel do app sem nada, e nenhum banco postgres", loja: ["DROP DATABASE postgres", "UPDATE pg_authid SET rolsuper = false, rolcanlogin = false WHERE oid = 10"]),
        Damage("papel do app com outro nome", loja: ["CREATE ROLE outro SUPERUSER", "SET SESSION AUTHORIZATION outro", "ALTER ROLE postgres RENAME TO eu"]),
        Damage("outro papel com o nome do app", loja: ["CREATE ROLE outro SUPERUSER", "SET SESSION AUTHORIZATION outro", "ALTER ROLE postgres RENAME TO eu", "CREATE ROLE postgres LOGIN"]),
        Damage("senha vencida, e o servidor a pede", loja: ["ALTER ROLE postgres PASSWORD 'x' VALID UNTIL '2001-01-01' CONNECTION LIMIT 0",
                                                            overwrite("hba_file", "local all all scram-sha-256"), "SELECT pg_reload_conf()"]),
        Damage("pg_hba.conf que recusa todo mundo", loja: [overwrite("hba_file", "local all all reject"), "SELECT pg_reload_conf()"]),
        Damage("pg_hba.conf que não se lê, com o servidor parado", loja: [overwrite("hba_file", "nada disso")]),
        Damage("postgresql.conf que não se lê", loja: [overwrite("config_file", "nothing disso = = 3")]),
        // Just above the limit: with 7000GB the server starts, and the whole Mac freezes.
        Damage("mais memória do que o Mac pode ceder", loja: ["ALTER SYSTEM SET shared_buffers = '\(PostgresServer.memoryLimit + 64)MB'"], rescue: .settings),
        Damage("mais memória, escrita no postgresql.conf", loja: [overwrite("config_file", "shared_buffers = \(PostgresServer.memoryLimit + 64)MB")]),
        Damage("um pouco mais de memória, que o Mac tem", loja: ["ALTER SYSTEM SET shared_buffers = '192MB'"]),
        Damage("sem conexões que sobrem", loja: ["ALTER SYSTEM SET max_connections = 1", "ALTER SYSTEM SET superuser_reserved_connections = 40"], rescue: .settings),
        Damage("outro endereço e outra porta", loja: ["ALTER SYSTEM SET listen_addresses = 'nada.invalid'", "ALTER SYSTEM SET port = 1", "ALTER SYSTEM SET unix_socket_directories = '/nada'"]),
        Damage("ssl sem certificado", loja: ["ALTER SYSTEM SET ssl = on"], rescue: .settings),
        Damage("shared_preload_libraries que não existe", loja: ["ALTER SYSTEM SET shared_preload_libraries = 'nada'"], rescue: .settings),
        Damage("outro pg_hba.conf", loja: ["ALTER SYSTEM SET hba_file = '/nada'"], rescue: .settings),
        Damage("session_preload_libraries no servidor", loja: ["ALTER SYSTEM SET session_preload_libraries = 'nada'", "SELECT pg_reload_conf()"], rescue: .settings),
        Damage("session_preload_libraries no papel", loja: ["ALTER ROLE postgres SET session_preload_libraries = 'nada'"], rescue: .settings),
        Damage("session_preload_libraries em todos", loja: ["ALTER ROLE ALL SET session_preload_libraries = 'nada'", "ALTER DATABASE store SET local_preload_libraries = 'nada'"], rescue: .settings),
        Damage("tudo só leitura", loja: ["ALTER SYSTEM SET default_transaction_read_only = on", "ALTER ROLE ALL SET default_transaction_read_only = on",
                                          "ALTER DATABASE postgres SET default_transaction_read_only = on", "SELECT pg_reload_conf()"]),
        Damage("prazo de um milissegundo", loja: ["ALTER ROLE ALL SET statement_timeout = 1", "ALTER ROLE postgres SET lock_timeout = 1", "ALTER ROLE postgres SET transaction_timeout = 1"]),
        Damage("mensagens em português e papel sem LOGIN", loja: ["ALTER SYSTEM SET lc_messages = 'pt_BR.UTF-8'", "SELECT pg_reload_conf()", "ALTER ROLE postgres NOLOGIN"]),
        Damage("event trigger que recusa o login", loja: ["CREATE FUNCTION outside() RETURNS event_trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'fora'; END $$",
                                                        "CREATE EVENT TRIGGER porta ON login EXECUTE FUNCTION outside()"], rescue: .loginTrigger),
        Damage("sem o schema de um capítulo", loja: ["DROP SCHEMA c22 CASCADE"]),
        Damage("transação preparada no banco store", loja: ["ALTER SYSTEM SET max_prepared_transactions = 5"], outside: { server in
            try server.restart()
            try server.connect(database: "store").execNow("BEGIN; LOCK TABLE c22.range; PREPARE TRANSACTION 'presa'")
        }),
        Damage("servidor parado por fora", outside: { $0.stop() }),
        Damage("servidor derrubado no meio", outside: { server in
            let pid = try #require(server.serverPID)
            kill(pid, SIGKILL)
            while server.isRunning { usleep(20_000) }
        }),
    ]

    /// A store with three products, a role and a WAL range, like chapter 22's.
    private static func small(_ folder: URL) throws -> StoreDatabase {
        let info = DatabaseInfo(bootstrap: "", seed: "CREATE TABLE products (id int PRIMARY KEY, name text); INSERT INTO products VALUES (1, 'a'), (2, 'b'), (3, 'c')", extensions: [],
                                setups: ["c22": "CREATE TABLE range (lsn pg_lsn); SELECT pg_switch_wal(); INSERT INTO range SELECT pg_current_wal_lsn()", "c27": "DROP ROLE IF EXISTS c27_ana; CREATE ROLE c27_ana"],
                                schema: [])
        return StoreDatabase(server: try PostgresServer(root: folder, port: 54320), info: info, language: .pt)
    }

    private static let repairFolder = root.deletingLastPathComponent().appendingPathComponent("sql-repair-tests")

    private static func damage(_ store: StoreDatabase, _ damage: Damage) throws {
        for (database, commands) in [(StoreDatabase.name, damage.loja), (StoreDatabase.gradingName, damage.copy)] where !commands.isEmpty {
            let c = try store.connect("teste", database: database)
            for sql in commands { try c.execNow(sql) }
        }
        try damage.outside?(store.server)
    }

    private static func products(_ store: StoreDatabase) throws -> String? {
        try store.connect("teste").execNow("SELECT count(*) FROM products").result.rows.first?.first ?? nil
    }

    private static func exists(_ table: String, _ store: StoreDatabase) throws -> Bool {
        try store.connect("teste").execNow("SELECT to_regclass('\(table)') IS NOT NULL").result.rows == [["t"]]
    }

    /// Whoever used version 0.7.0 has the three databases under the old names; a `loja` the learner
    /// created later stays.
    @Test func theDatabasesOfTheOldNamesAreReplaced() throws {
        _ = Self.shared
        let store = try Self.small(Self.repairFolder)
        defer { store.server.stop() }
        try store.reset()
        func names() throws -> [String] {
            try store.server.administrator().execNow("SELECT datname FROM pg_database WHERE datname ~ '^(loja|store)' ORDER BY 1").result.rows.compactMap { $0[0] }
        }
        let current = ["store", "store_grading", "store_template"]
        for (new, old) in [("store", "loja"), ("store_grading", "loja_correcao"), ("store_template", "loja_modelo")] {
            try store.server.administrator().execNow("ALTER DATABASE \(new) RENAME TO \(old)")
        }
        try store.server.administrator().execNow("COMMENT ON DATABASE loja_modelo IS 'v8:antes|'")
        try store.prepare()
        #expect(try names() == current)

        try store.server.administrator().execNow("CREATE DATABASE loja")
        try store.server.administrator().execNow("COMMENT ON DATABASE store_template IS 'v8:antes|'")
        try store.prepare()
        #expect(try names() == ["loja"] + current)
        try store.server.administrator().execNow("DROP DATABASE loja")
    }

    /// Each state twice: closing and opening the course, and restoring with it open.
    @Test(.timeLimit(.minutes(2)), arguments: damages) func theCourseOpensAndResetsFromAnyState(_ damage: Damage) throws {
        // The lock against other test processes comes with their server.
        _ = Self.shared
        let store = try Self.small(Self.repairFolder)
        defer { store.server.stop() }
        try store.reset()
        let course = try ServerState(store.server.administrator())
        try store.connect("teste").execNow("CREATE TABLE from_student (id int)")

        try Self.damage(store, damage)
        // Quitting the app stops the server.
        store.server.stop()
        let opened = try Self.small(Self.repairFolder).prepare()
        #expect(opened.failures.isEmpty)
        #expect(opened.rescue == damage.rescue)
        #expect(try Self.products(store) == "3")
        #expect(try Self.exists("from_student", store) == damage.keeps)
        try store.renewGradingCopy()

        try store.reset()
        try Self.damage(store, damage)
        try store.reset()
        #expect(try Self.products(store) == "3")
        #expect(try !Self.exists("from_student", store))
        let left = try ServerState(store.server.administrator())
        #expect(left == course, "\(Set(left.items).symmetricDifference(course.items).map { $0.undo ?? $0.redo ?? "" })")
        #expect(try store.connect("teste").execNow("SHOW shared_buffers").result.rows == [["128MB"]])
        #expect(try store.connectToGrade("teste").execNow("SELECT count(*) FROM products").result.rows == [["3"]])
        // The learner's CREATE DATABASE also goes back to how it was at the start.
        try store.connect("teste").execNow("CREATE DATABASE new_one")
        #expect(try store.connect("teste", database: "new_one").execNow("SELECT to_regclass('leftover') IS NULL, to_regnamespace('public') IS NOT NULL").result.rows == [["t", "t"]])
    }

    /// What no command can fix: opening says why and deletes nothing, and only the learner's
    /// request remakes the cluster.
    @MainActor @Test(.timeLimit(.minutes(2))) func aBrokenClusterIsMadeAgainOnlyWhenAsked() async throws {
        _ = Self.shared
        let folder = Self.repairFolder
        let small = try Self.small(folder)
        defer { small.server.stop() }
        try small.prepare()
        try small.connect("teste").execNow("DROP TABLE IF EXISTS from_student; CREATE TABLE from_student (id int)")
        small.server.stop()
        let log = try String(contentsOf: small.server.logFile, encoding: .utf8)
        try (log + "2001-01-01 00:00:00 GMT [1] FATAL:  linha de outro dia\n").write(to: small.server.logFile, atomically: false, encoding: .utf8)
        let data = small.server.dataDirectory
        let control = data.appendingPathComponent("global/pg_control"), neighbor = folder.appendingPathComponent("progress.json")
        try Data("progresso".utf8).write(to: neighbor)
        defer { try? FileManager.default.removeItem(at: neighbor) }
        try FileManager.default.removeItem(at: control)

        let db = DatabaseService(info: small.info, language: .pt, server: { try PostgresServer(root: folder, port: 54320) })
        await db.start()
        #expect(db.hasFailed && db.canReset)
        #expect("\(db.status)".contains("pg_control"), "the reason is this start's, not that of an old log line: \(db.status)")
        #expect(FileManager.default.fileExists(atPath: data.appendingPathComponent("PG_VERSION").path), "opening does not delete")

        await db.resetStore()
        #expect(db.isReady, "\(db.status)")
        #expect(try Self.products(small) == "3")
        #expect(try !Self.exists("from_student", small))
        #expect(try String(contentsOf: neighbor, encoding: .utf8) == "progresso")
        #expect(try await db.run { try $0.execNow("SELECT count(*) FROM products").result.rows } == [["3"]])
        #expect(try await db.grade { try $0.execNow("SELECT count(*) FROM products").result.rows } == [["3"]])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("pgdata") } == ["pgdata"])
        await db.gradingQueue?.value
        await db.shutdown()
    }

    @Test func theReasonOfAFailedStartIsShort() {
        #expect(PostgresServer.reason(in: "2026-12-30 03:02:09.417 PST [1] LOG:  a\n2026-12-30 03:02:09.417 PST [1] FATAL:  could not access file \"x\"\n2026 LOG:  shut down") == "FATAL:  could not access file \"x\"")
        #expect(PostgresServer.reason(in: "postgres: could not find it\nExpected here\n") == "postgres: could not find it Expected here")
        #expect(PostgresServer.reason(in: "") == nil)
    }

    /// A card that drops the `postgres` database doesn't break the next one.
    @MainActor @Test func theNextCardRunsAfterOneThatDroppedPostgres() async throws {
        _ = Self.shared
        let store = try Self.small(Self.repairFolder)
        defer { store.server.stop() }
        try store.reset()
        let db = DatabaseService(ready: store, language: .pt)
        for _ in 1...2 {
            #expect(try await db.grade { try ScriptRunner.run($0, "COMMIT; DROP DATABASE postgres; VACUUM products;").error } == nil)
        }
        #expect(try await db.grade { try $0.execNow("SELECT count(*) FROM products").result.rows } == [["3"]])
        // The copy swap goes on in the background, and would drop the connections of the next test
        // in this same folder.
        await db.gradingQueue?.value
    }

    /// After a power failure, the number in `postmaster.pid` may belong to another program.
    @Test func anotherProgramWithTheOldNumberIsLeftAlone() throws {
        _ = Self.shared
        let store = try Self.small(Self.repairFolder)
        defer { store.server.stop() }
        try store.prepare()
        store.server.stop()
        let other = Process()
        other.executableURL = URL(fileURLWithPath: "/bin/sleep")
        other.arguments = ["60"]
        try other.run()
        defer { other.terminate() }
        let old = "\(other.processIdentifier)\n\(store.server.dataDirectory.path)\n1\n54320\n\(store.server.socketDirectory.path)\n\n  1  1\nready   \n"
        for lock in ["pgdata/postmaster.pid", "run/.s.PGSQL.54320.lock"] {
            try old.write(to: Self.repairFolder.appendingPathComponent(lock), atomically: true, encoding: .utf8)
        }
        #expect(!store.server.isRunning)
        store.server.stop()
        try store.prepare()
        #expect(try Self.products(store) == "3")
        #expect(other.isRunning)
    }

    /// The app only deletes its own `pgdata`, when stopped; of a shortcut, only the shortcut.
    @Test func onlyTheCoursesOwnFolderIsEverDeleted() throws {
        let fm = FileManager.default
        let place = fm.temporaryDirectory.appendingPathComponent("sql-destroy-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: place) }
        let other = place.appendingPathComponent("outro"), root = place.appendingPathComponent("curso")
        for folder in [other, root] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        try Data().write(to: other.appendingPathComponent("PG_VERSION"))
        let server = try PostgresServer(root: root, port: 54321)
        try fm.createSymbolicLink(at: server.dataDirectory, withDestinationURL: other)
        try server.destroy()
        #expect(fm.fileExists(atPath: other.appendingPathComponent("PG_VERSION").path))
        #expect((try? fm.attributesOfItem(atPath: server.dataDirectory.path)) == nil)
        try server.destroy()
    }
}
