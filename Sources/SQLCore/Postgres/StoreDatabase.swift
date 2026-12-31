import Foundation
import LearnCore
import Synchronization

/// The guide's "store" database. The first time, it creates `store_template` with extensions, seed
/// and the schemas of all chapters (c02, c03…), and marks it as a template. The databases in use
/// are copies of it (FILE_COPY, half a second): `store`, where the user runs examples and queries,
/// and `store_grading`, where the graders run. Restoring a database means deleting the copy and
/// copying again.
public final class StoreDatabase: Sendable {
    public static let name = "store"
    public static let gradingName = "store_grading"
    public static let template = "store_template"
    /// The names these three databases had up to version 0.7.0, the template's last.
    private static let formerNames = ["loja", "loja_correcao", "loja_modelo"]
    /// Goes up when the way the template is built changes, or the text of `ServerState`'s commands,
    /// which is stored in its comment: old databases are remade.
    static let buildVersion = 9

    public let server: PostgresServer
    public let info: DatabaseInfo
    /// Only for the progress and error messages.
    public let language: AppLanguage
    /// In each database, the WAL segment where `refreshWALRanges` started writing.
    private let walSegments = Mutex<[String: String]>([:])

    public init(server: PostgresServer, info: DatabaseInfo, language: AppLanguage = .en) {
        self.server = server
        self.info = info
        self.language = language
    }

    /// What the app had to undo so the course could open, after a learner's script.
    public enum Rescue: Sendable, Equatable {
        /// The parameters saved with ALTER SYSTEM, ALTER ROLE or ALTER DATABASE.
        case settings
        /// An ON login event trigger on the store database, which was disabled.
        case loginTrigger
        /// The whole store database, which went back to the original.
        case store
    }

    public struct Preparation: Sendable {
        /// The chapters whose setup failed (the rest of the guide works without them).
        public var failures: [String: String] = [:]
        public var rescue: Rescue?
    }

    /// Starts the server and ensures the template and the copy exist. `progress` receives the step
    /// and the fraction done.
    @discardableResult
    public func prepare(progress: @Sendable (String, Double) -> Void = { _, _ in }) throws -> Preparation {
        let lang = language
        progress(lang.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), 0)
        try server.start()
        let admin = try administrator()
        let built = try readyTemplate(admin)
        var out = Preparation()
        out.failures = try built?.failures ?? buildTemplate(admin, progress: progress)
        if try built == nil || !exists(Self.name, admin) {
            progress(lang.t("Copying the \(Self.name) database", "Copiando o banco \(Self.name)"), 0.97)
            try copyTemplate(to: Self.name, admin)
        } else {
            // The learner may have dropped or changed that chapter's tables: the course opens anyway.
            try? refreshWALRanges(in: Self.name, lockTimeout: "3s")
            out.rescue = try openStore(admin, course: built?.course)
        }
        if out.rescue == nil, server.droppedSettings.withLock({ $0 }) { out.rescue = .settings }
        server.droppedSettings.withLock { $0 = false }
        try copyTemplate(to: Self.gradingName, admin)
        progress(lang.t("Ready", "Pronto"), 1)
        return out
    }

    /// The app connects to the store database as the learner, with what they saved in effect, and
    /// what they saved can block the way in. It undoes the minimum for the door to open; the whole
    /// database, only if nothing else worked.
    private func openStore(_ admin: PGConnection, course: ServerState?) throws -> Rescue? {
        if (try? check()) != nil { return nil }
        try course?.restore(on: admin, only: .setting)
        if (try? check(tries: 20)) != nil { return .settings }
        if let inside = try? server.administrator(database: Self.name),
           let triggers = try? inside.execNow("SELECT quote_ident(evtname) FROM pg_event_trigger WHERE evtevent = 'login'").result.rows {
            for name in triggers.compactMap({ $0[0] }) { _ = try? inside.execNow("ALTER EVENT TRIGGER \(name) DISABLE") }
        }
        if (try? check()) != nil { return .loginTrigger }
        try copyTemplate(to: Self.name, admin)
        try check()
        return .store
    }

    /// Connects to the store database as the learner and leaves. After a pg_reload_conf(), it takes
    /// more than one try: that returns before the server rereads the configuration.
    private func check(tries: Int = 1) throws {
        for _ in 1..<tries {
            if (try? connect("check")) != nil { return }
            usleep(50_000)
        }
        _ = try connect("check")
    }

    /// Returns the store database and the server to the course state: what saved scripts did
    /// outside the database goes away, such as a role, an ALTER ROLE … SET or an ALTER SYSTEM. If
    /// the server still isn't right even then, the cluster is remade, which costs the learner the
    /// same and takes longer; only then is `progress` called.
    @discardableResult
    public func reset(progress: @Sendable (String, Double) -> Void = { _, _ in }) throws -> Preparation {
        do {
            let failures = try restoreCourse()
            server.droppedSettings.withLock { $0 = false }
            return Preparation(failures: failures)
        } catch {
            progress(language.t("Creating the course's server again", "Criando de novo o servidor do curso"), 0)
            try server.destroy()
            return try prepare(progress: progress)
        }
    }

    private func restoreCourse() throws -> [String: String] {
        try server.start()
        let admin = try administrator()
        try renewTemplate1(admin)
        // Before reading the saved parameters: the server can't get past a postgresql.conf with an error.
        let rewritten = try server.renewConfiguration()
        // Those that only apply at startup would stay in the server until the app closes.
        let restarts = try rewritten || !admin.execNow("""
            SELECT 1 FROM pg_file_settings f JOIN pg_settings s ON lower(s.name) = lower(f.name)
            WHERE f.sourcefile LIKE '%/postgresql.auto.conf' AND s.context = 'postmaster'
            """).result.rows.isEmpty
        try ensureTemplate(admin)
        let ready = try marker(admin)
        let course = ready?.course
        let remade: Set = [Self.name, Self.gradingName]
        // Before, because the template may have another name or be in another place; after, because
        // a role with tables in the store database only goes once they do.
        try course?.restore(on: admin, ignoring: remade)
        try copyTemplate(to: Self.name, admin)
        try course?.restore(on: admin, ignoring: remade)
        try copyTemplate(to: Self.gradingName, admin)
        if restarts { try server.restart() }
        try check(tries: 20)
        return ready?.failures ?? [:]
    }

    /// The learner's CREATE DATABASE copies template1, which is also a database that can be written
    /// to and deleted.
    private func renewTemplate1(_ admin: PGConnection) throws {
        guard try exists("template0", admin) else {
            throw PGError(message: language.t("template0 is missing, and every new database comes from it.", "Falta o template0, e todo banco novo sai dele."))
        }
        if try exists("template1", admin) { try admin.execNow("ALTER DATABASE template1 IS_TEMPLATE false") }
        try drop("template1", admin)
        try admin.execNow("CREATE DATABASE template1 TEMPLATE template0 IS_TEMPLATE true")
        // As initdb leaves it.
        try admin.execNow("REVOKE CREATE, TEMPORARY ON DATABASE template1 FROM PUBLIC")
        try admin.execNow("COMMENT ON DATABASE template1 IS 'default template for new databases'")
    }

    /// Replaces the graders' database with a fresh copy of the template. Even when rolled back, a
    /// grading run's writes leave extra pages in the tables, and the planner estimates rows from
    /// the file size: without this, the plans drift from the guide's as the user uses the app. With
    /// `before`, it also undoes what the script changed on the server, outside the database.
    public func renewGradingCopy(restoring before: ServerState? = nil) throws {
        let admin = try administrator()
        try before?.restore(on: admin)
        try ensureTemplate(admin)
        try copyTemplate(to: Self.gradingName, admin)
        try before?.restore(on: admin, ignoring: [Self.gradingName])
        if try !exists(Self.name, admin) { try copyTemplate(to: Self.name, admin) }
    }

    /// The template is also a database on the server, and a script may have deleted it.
    private func ensureTemplate(_ admin: PGConnection) throws {
        if try readyTemplate(admin) == nil { try buildTemplate(admin) { _, _ in } }
    }

    /// The ready template, back under its name if a script changed it: building another takes more
    /// than half a minute.
    private func readyTemplate(_ admin: PGConnection) throws -> (failures: [String: String], course: ServerState)? {
        if let ready = try marker(admin) { return ready }
        let renamed = try admin.execNow("SELECT quote_ident(datname) FROM pg_database WHERE starts_with(shobj_description(oid, 'pg_database'), '\(templateMarker)|')").result.rows
        guard let name = renamed.first?.first ?? nil else { return nil }
        _ = try? admin.execNow("ALTER DATABASE \(name) RENAME TO \(Self.template)")
        return try marker(admin)
    }

    /// The server lets us into the store database and the grading copy, and still has the sessions
    /// the app opened: a connection is only known to be lost after a command fails on it.
    public func answers(keeping sessions: [Int32]) -> Bool {
        guard let c = try? connect("check"), (try? connectToGrade("check")) != nil,
              let rows = try? c.execNow("SELECT pid FROM pg_stat_activity").result.rows else { return false }
        return Set(sessions).isSubset(of: rows.compactMap { $0[0].flatMap(Int32.init) })
    }

    public func connect(_ purpose: String, database: String? = nil) throws -> PGConnection {
        try server.connect(database: database ?? Self.name, applicationName: "Learn Things · \(purpose)")
    }

    /// The graders' connection, with the course parameters: an ALTER ROLE … SET or an ALTER SYSTEM
    /// the learner saved would change the plans, and a correct answer would be rejected.
    public func connectToGrade(_ purpose: String) throws -> PGConnection {
        try connectAsCourse(purpose, database: Self.gradingName)
    }

    private func connectAsCourse(_ purpose: String, database: String) throws -> PGConnection {
        let course = PostgresServer.settings.map { "('\($0.name)', '\($0.value)')" }.joined(separator: ", ")
        let rows = try server.administrator().execNow("""
            WITH course (name, value) AS (VALUES \(course)), changed AS (
              SELECT lower(split_part(entry, '=', 1)) AS name FROM pg_db_role_setting, unnest(setconfig) AS entry
              UNION SELECT lower(name) FROM pg_file_settings WHERE sourcefile LIKE '%/postgresql.auto.conf'
              UNION SELECT name FROM course
            )
            SELECT s.name, coalesce(c.value, (SELECT f.setting FROM pg_file_settings f WHERE lower(f.name) = lower(s.name)
                                              AND f.sourcefile NOT LIKE '%/postgresql.auto.conf' ORDER BY f.seqno DESC LIMIT 1), s.boot_val, '')
            FROM pg_settings s JOIN changed ON changed.name = lower(s.name) LEFT JOIN course c ON c.name = lower(s.name)
            WHERE s.context IN ('user', 'superuser') AND s.name <> 'TimeZone'
            """).result.rows
        return try server.connect(database: database, applicationName: "Learn Things · \(purpose)",
                                  options: rows.map { ($0[0] ?? "", $0[1] ?? "") } + [("role", "none")])
    }

    /// The connection that creates and drops databases, one at a time across the whole server.
    /// Someone who closes the app in the middle of preparation leaves the server running and
    /// finishing the `CREATE DATABASE`, which doesn't show up in `pg_database` yet: the next launch
    /// tried to create the same database and stopped with a raw 23505. The lock belongs to the
    /// session, and the server releases it when it notices the previous app is gone.
    private func administrator() throws -> PGConnection {
        let admin = try server.administrator()
        try admin.execNow("SELECT pg_advisory_lock(\(Self.administrationLock))")
        return admin
    }

    private static let administrationLock = 7_105_116

    private func copyTemplate(to database: String, _ admin: PGConnection? = nil) throws {
        let admin = try admin ?? administrator()
        try drop(database, admin)
        // FILE_COPY copies the files without sending the ~350 MB through the WAL.
        try admin.execNow("CREATE DATABASE \(database) TEMPLATE \(Self.template) STRATEGY FILE_COPY")
        try refreshWALRanges(in: database)
    }

    /// The databases from before the rename would take up 350 MB each. They only go if the template
    /// has the app's mark: a `loja` database the learner created later is theirs.
    private func dropFormerDatabases(_ admin: PGConnection) throws {
        let template = Self.formerNames.last!
        guard try !admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(template)' AND shobj_description(oid, 'pg_database') ~ '^v[0-9]+:'").result.rows.isEmpty else { return }
        try admin.execNow("ALTER DATABASE \(template) IS_TEMPLATE false")
        for database in Self.formerNames { try drop(database, admin) }
    }

    private func exists(_ database: String, _ admin: PGConnection) throws -> Bool {
        try !admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(database)'").result.rows.isEmpty
    }

    /// A subscription or a prepared transaction (PREPARE TRANSACTION) blocks DROP DATABASE on its
    /// database, even with FORCE, and without this step no new copy would ever be born.
    private func drop(_ database: String, _ admin: PGConnection) throws {
        do { try admin.execNow("DROP DATABASE IF EXISTS \(database) WITH (FORCE)") } catch let e as PGError {
            guard e.code == "55006" else { throw e }
            try admin.execNow("ALTER DATABASE \(database) ALLOW_CONNECTIONS true CONNECTION LIMIT -1")
            // In a block, so the connection closes before the second DROP.
            do {
                let inside = try server.administrator(database: database)
                let prepared = try inside.execNow("SELECT quote_literal(gid) FROM pg_prepared_xacts WHERE database = current_database()")
                for gid in prepared.result.rows.compactMap({ $0[0] }) { try inside.execNow("ROLLBACK PREPARED \(gid)") }
                let names = try inside.execNow("SELECT quote_ident(subname) FROM pg_subscription WHERE subdbid = (SELECT oid FROM pg_database WHERE datname = current_database())")
                for name in names.result.rows.compactMap({ $0[0] }) {
                    for command in ["ALTER SUBSCRIPTION \(name) DISABLE", "ALTER SUBSCRIPTION \(name) SET (slot_name = NONE)", "DROP SUBSCRIPTION \(name)"] { try inside.execNow(command) }
                }
            }
            try admin.execNow("DROP DATABASE IF EXISTS \(database) WITH (FORCE)")
        }
    }

    private var templateMarker: String { "v\(Self.buildVersion):\(info.fingerprint)" }

    /// Setups that write a known WAL range (starting from `pg_switch_wal()`) store LSNs that are
    /// only valid while those segments exist. The copy inherits the template's LSNs, so the range
    /// is written again: it empties the tables it fills and repeats the commands.
    private func refreshWALRanges(in database: String, lockTimeout: String = "0") throws {
        let walSetups = info.setups.filter { $0.value.contains("pg_switch_wal()") }
        guard !walSetups.isEmpty else { return }
        let db = try server.administrator(database: database)
        try db.execNow("SET lock_timeout = '\(lockTimeout)'")
        let segment = try db.execNow("SELECT pg_walfile_name(pg_current_wal_insert_lsn())").result.rows.first?.first ?? nil
        for (schema, setup) in walSetups.sorted(by: { $0.key < $1.key }) {
            let statements = Self.statements(ofSetup: setup, schema: schema)
            guard let first = statements.firstIndex(where: { $0.contains("pg_switch_wal()") }) else { continue }
            let replay = statements[first...]
            let filled = Set(replay.compactMap(Self.insertTarget))
            guard !filled.isEmpty else { continue }
            let script = "TRUNCATE \(filled.sorted().joined(separator: ", "));\n" + replay.joined(separator: ";\n")
            let run = try ScriptRunner.run(db, script, searchPath: "\(schema), public", mode: .raw)
            if let e = run.error {
                throw PGError(
                    code: e.code,
                    message: language.t(
                        "Replaying WAL for \(schema) failed: \(e.message)",
                        "Regravar o WAL do \(schema) falhou: \(e.message)"
                    )
                )
            }
        }
        walSegments.withLock { $0[database] = segment }
    }

    /// Each check spends one WAL segment, and a heavy script spends several: after about 17, the
    /// server has already recycled the range, and reading its LSNs gives 58P01. Whoever runs a
    /// script asks first; the file on disk answers without a query.
    public func hasLostWALRanges(in database: String) -> Bool {
        guard let segment = walSegments.withLock({ $0[database] }) else { return false }
        return !FileManager.default.fileExists(atPath: server.dataDirectory.appending(path: "pg_wal/\(segment)").path)
    }

    /// Fails if the learner dropped the range's tables or has them locked in another session.
    public func renewWALRanges(in database: String) throws {
        try refreshWALRanges(in: database, lockTimeout: "3s")
    }

    /// The commands of a chapter's setup, with the table-less `ANALYZE;` limited to the chapter's
    /// schema and public. In the original guide each chapter was prepared on its own; here all
    /// schemas live in the same database, and an ANALYZE of the whole database wiped the statistics
    /// another chapter left stale on purpose (chapter 16 teaches with them).
    static func statements(ofSetup setup: String, schema: String) -> [String] {
        SQLText.split(setup).flatMap { statement -> [String] in
            let bare = SQLText.stripComments(statement.text).trimmingCharacters(in: .whitespacesAndNewlines)
            func matches(_ pattern: String) -> Bool { bare.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
            guard matches(#"^(VACUUM\s+)?ANALYZE\b"#) else { return [statement.text] }
            guard matches(#"^ANALYZE\s*;?$"#) else { return wholeSample(statement.text, schema: schema) }
            return wholeSample("""
                DO $$
                DECLARE t regclass;
                BEGIN
                  FOR t IN SELECT c.oid FROM pg_class c
                           WHERE c.relnamespace IN ('\(schema)'::regnamespace, 'public'::regnamespace) AND c.relkind IN ('r', 'm', 'p')
                  LOOP EXECUTE 'ANALYZE ' || t; END LOOP;
                END $$
                """, schema: schema)
        }
    }

    /// The `ANALYZE` reading the whole table. Above 30,000 rows it draws a random sample, and each
    /// Mac built the template with slightly different statistics: where two plans cost almost the
    /// same, an exercise's official solution passed on one and was rejected on another. The sample
    /// size comes from the table's largest statistics target, so a temporary statistics object
    /// raises it without changing what `pg_stats` keeps for each column (100 common values, 100
    /// buckets).
    ///
    /// Only in the chapters where that happens: from 13 on, the sample and its error are the
    /// subject of the lessons, and 15 has a whole figure about the estimates it gives.
    private static func wholeSample(_ analyze: String, schema: String) -> [String] {
        guard ["c05", "c07", "c08"].contains(schema) else { return [analyze] }
        return ["""
        DO $$
        DECLARE t record;
        BEGIN
          FOR t IN SELECT c.oid, c.oid::regclass AS table_name,
                          (SELECT quote_ident(attname) FROM pg_attribute WHERE attrelid = c.oid AND attnum > 0 AND NOT attisdropped ORDER BY attnum LIMIT 1) AS column_name
                   FROM pg_class c
                   WHERE c.relnamespace IN ('\(schema)'::regnamespace, 'public'::regnamespace) AND c.relkind IN ('r', 'm')
                     AND pg_relation_size(c.oid) > 800000
          LOOP
            EXECUTE format('CREATE STATISTICS app_sample_%s ON (%s IS NULL) FROM %s', t.oid, t.column_name, t.table_name);
            EXECUTE format('ALTER STATISTICS app_sample_%s SET STATISTICS 10000', t.oid);
          END LOOP;
        END $$
        """, analyze, """
        DO $$
        DECLARE s record;
        BEGIN
          FOR s IN SELECT stxnamespace::regnamespace AS schema_name, stxname FROM pg_statistic_ext WHERE stxname LIKE 'app\\_sample\\_%'
          LOOP EXECUTE format('DROP STATISTICS %s.%I', s.schema_name, s.stxname); END LOOP;
        END $$
        """]
    }

    private static func insertTarget(_ statement: String) -> String? {
        let words = SQLText.stripComments(statement).split(whereSeparator: \.isWhitespace)
        guard words.count > 2, words[0].uppercased() == "INSERT", words[1].uppercased() == "INTO" else { return nil }
        return String(words[2].prefix { $0 != "(" })
    }

    @discardableResult
    private func buildTemplate(_ admin: PGConnection, progress: @Sendable (String, Double) -> Void) throws -> [String: String] {
        let lang = language
        progress(lang.t("Creating the \(Self.name) database", "Criando o banco \(Self.name)"), 0.02)
        if try exists(Self.template, admin) { try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE false") }
        for database in [Self.name, Self.gradingName, Self.template] { try drop(database, admin) }
        try dropFormerDatabases(admin)
        try ServerState(admin).dropRoles(on: admin)
        let leftover = try ServerState(admin)
        // template1 may have leftovers from a script; template0 doesn't.
        try admin.execNow("CREATE DATABASE \(Self.template) TEMPLATE \(exists("template0", admin) ? "template0" : "template1")")
        var failures: [String: String] = [:]
        do {
            // In a block so the connection closes before the COMMENT: a template isn't copied while
            // people are connected to it. With the course parameters: a default_statistics_target
            // saved by the learner would end up in the template's statistics.
            let db = try connectAsCourse("template", database: Self.template)
            progress(lang.t("Installing extensions", "Instalando extensões"), 0.05)
            try check(ScriptRunner.run(db, info.bootstrap, mode: .raw), "bootstrap")
            progress(lang.t("Loading \(Self.name) data", "Carregando os dados do \(Self.name)"), 0.1)
            try check(ScriptRunner.run(db, info.seed, mode: .raw), "seed")
            let chapters = info.setups.keys.sorted { (Int($0.dropFirst()) ?? 0) < (Int($1.dropFirst()) ?? 0) }
            for (k, id) in chapters.enumerated() {
                let num = Int(id.dropFirst()) ?? 0
                progress(
                    lang.t("Preparing chapter \(num)", "Preparando o capítulo \(num)"),
                    0.15 + 0.8 * Double(k) / Double(max(chapters.count, 1))
                )
                try db.execNow("CREATE SCHEMA IF NOT EXISTS \(id)")
                let setup = Self.statements(ofSetup: info.setups[id] ?? "", schema: id).joined(separator: ";\n")
                let run = try ScriptRunner.run(db, setup, searchPath: "\(id), public", mode: .raw)
                if let e = run.error { failures[id] = e.message }
                _ = try? db.execNow("ROLLBACK")
            }
        }
        try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE true")
        let course = try ServerState(admin).course(leftover: leftover, settings: PostgresServer.settings.map(\.name))
        let marker = [templateMarker, failures.keys.sorted().joined(separator: ","), String(decoding: try JSONEncoder().encode(course), as: UTF8.self)]
        try admin.execNow("COMMENT ON DATABASE \(Self.template) IS \(NestedTransaction.literal(marker.joined(separator: "|")))")
        return failures
    }

    private func check(_ run: ScriptRun, _ what: String) throws {
        if let e = run.error {
            throw PGError(
                code: e.code,
                message: language.t(
                    "Database \(what) failed at “\(run.errorStatement?.words ?? "")”: \(e.message)",
                    "O \(what) do banco falhou em “\(run.errorStatement?.words ?? "")”: \(e.message)"
                )
            )
        }
    }

    /// What the template keeps in its comment: the chapters that failed and the server state when
    /// it became ready. `nil` if there is no template, or if it's from another version.
    private func marker(_ admin: PGConnection) throws -> (failures: [String: String], course: ServerState)? {
        let text = try admin.execNow("SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = '\(Self.template)' AND datconnlimit <> -2").result.rows.first?.first ?? nil
        let parts = (text ?? "").split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == templateMarker, let course = try? JSONDecoder().decode(ServerState.self, from: Data(parts[2].utf8)) else { return nil }
        let failed = language.t("setup failed while creating the database", "o setup falhou ao criar o banco")
        return (Dictionary(uniqueKeysWithValues: parts[1].split(separator: ",").map { (String($0), failed) }), course)
    }
}
