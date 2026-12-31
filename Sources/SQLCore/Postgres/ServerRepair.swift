import Foundation

/// The learner is a superuser on the course server, and can leave it in a state where the app can't
/// get in anymore: without the `postgres` database, with the app's role renamed or without LOGIN,
/// with a `pg_hba.conf` that rejects everyone. Each step of the repair asks for more than the
/// previous one, and none touches the data. The last resort, `destroy`, only happens on request.
extension PostgresServer {
    /// The database the app connects to in order to fix the server.
    static let home = "postgres"

    /// The connection the app uses to fix the server. It has to open and be able to write even
    /// after the learner runs ALTER ROLE on the app's role: SET of a library that doesn't exist, of
    /// `role` or of `default_transaction_read_only`. Whatever still prevents it from opening is
    /// fixed first.
    func administrator(database: String = home) throws -> PGConnection {
        if let c = try? enter(database) { return c }
        return try repairing.withLock {
            let admin = try enterRepairing()
            guard database != Self.home else { return admin }
            // A database that DROP DATABASE left half-done has its limit at -2, and doesn't come back.
            try admin.execNow("UPDATE pg_database SET datallowconn = true WHERE datname = '\(database)' AND datconnlimit <> -2")
            return try enter(database)
        }
    }

    private func enter(_ database: String) throws -> PGConnection {
        try connect(database: database, applicationName: "Learn Things · admin", options: [
            ("role", "none"), ("session_preload_libraries", ""), ("local_preload_libraries", ""), ("default_transaction_read_only", "off"),
            ("default_transaction_isolation", "read committed"), ("statement_timeout", "0"), ("lock_timeout", "0"), ("transaction_timeout", "0"),
            ("idle_session_timeout", "0"), ("idle_in_transaction_session_timeout", "0"), ("search_path", "\"$user\", public"), ("event_triggers", "off"),
        ])
    }

    /// From the lightest to the heaviest. The server's message doesn't pick the step: it changes
    /// with `lc_messages`.
    private func enterRepairing() throws -> PGConnection {
        var problem: any Error
        do { return try enter(Self.home) } catch { problem = error }
        for step in [repairFromInside, repairAlone, repairConfiguration] {
            do {
                try step()
                return try enter(Self.home)
            } catch { problem = error }
        }
        throw problem
    }

    /// The app's role and the `postgres` database as initdb left them. These are the numbers that
    /// don't change (10 and 5), and the access goes straight to the catalog because a role can't
    /// rename itself. One command per line: that's how single-user mode reads them.
    private static let catalogRepair = [
        "UPDATE pg_authid SET rolname = 'postgres_' || oid WHERE rolname = 'postgres' AND oid <> 10",
        "UPDATE pg_authid SET rolname = 'postgres', rolsuper = true, rolcanlogin = true WHERE oid = 10",
        "UPDATE pg_database SET datname = 'postgres' WHERE oid = 5 AND NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'postgres')",
        "UPDATE pg_database SET datallowconn = true WHERE datname = 'postgres'",
        // These fail when it exists, which is what we want. The last two are for those who also
        // dropped initdb's templates: to get in, a copy of any database will do.
        "CREATE DATABASE postgres TEMPLATE template0",
        "CREATE DATABASE postgres TEMPLATE template1",
        "CREATE DATABASE postgres TEMPLATE \(StoreDatabase.template) STRATEGY FILE_COPY",
    ]

    /// The databases we can connect to when `postgres` is missing.
    private static let otherDoors = ["template1", StoreDatabase.name, StoreDatabase.template, StoreDatabase.gradingName]

    private func repairFromInside() throws {
        for door in Self.otherDoors {
            guard let c = try? enter(door) else { continue }
            for command in Self.catalogRepair { _ = try? c.execNow(command) }
            return
        }
    }

    /// With nobody able to log in, only single-user mode is left, with the server stopped: it
    /// doesn't check role, password or ALLOW_CONNECTIONS.
    private func repairAlone() throws {
        try halt()
        for door in [Self.home, "template0"] + Self.otherDoors {
            let options = ["session_preload_libraries=", "local_preload_libraries=", "default_transaction_read_only=off"].flatMap { ["-c", $0] }
            let input = Self.catalogRepair.joined(separator: "\n") + "\n"
            if (try? run("postgres", ["--single"] + options + ["-D", dataDirectory.path, door], input: input)) != nil { break }
        }
        try launch()
    }

    private func repairConfiguration() throws {
        try halt()
        // An ALTER SYSTEM can point the server to other files.
        try clearSettings()
        _ = try renewConfiguration()
        try repairAlone()
    }

    /// The configuration files as initdb writes them: a `COPY … TO` can reach all of them. False if
    /// they were already like that.
    func renewConfiguration() throws -> Bool {
        let fm = FileManager.default
        let fresh = dataDirectory.deletingLastPathComponent().appendingPathComponent("pgdata-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: fresh) }
        try initialize(fresh)
        var changed = false
        for name in ["postgresql.conf", "pg_hba.conf", "pg_ident.conf"] {
            let original = try Data(contentsOf: fresh.appendingPathComponent(name)), file = dataDirectory.appendingPathComponent(name)
            guard (try? Data(contentsOf: file)) != original else { continue }
            try original.write(to: file, options: .atomic)
            changed = true
        }
        return changed
    }

    /// Empties postgresql.auto.conf; the app's settings come back in `configure`. False if it only had those.
    @discardableResult
    func clearSettings() throws -> Bool {
        let file = dataDirectory.appendingPathComponent("postgresql.auto.conf")
        let lines = String(decoding: (try? Data(contentsOf: file)) ?? Data(), as: UTF8.self).split(separator: "\n")
        let own = Set(Self.settings.map { "\($0.name) = '\($0.value)'" })
        guard lines.contains(where: { !$0.hasPrefix("#") && !own.contains(String($0)) }) else { return false }
        try "# Do not edit this file manually!\n".write(to: file, atomically: true, encoding: .utf8)
        droppedSettings.withLock { $0 = true }
        return true
    }

    // MARK: The process

    /// This folder's server, if it's running. The number written in `postmaster.pid` isn't enough:
    /// after a power outage it may belong to another program, which `pg_ctl stop` would kill.
    /// Whatever works in this folder is the server.
    var serverPID: pid_t? { livingServer(in: dataDirectory.appendingPathComponent("postmaster.pid")) }

    private func livingServer(in lock: URL) -> pid_t? {
        guard let text = try? String(contentsOf: lock, encoding: .utf8), let pid = text.split(separator: "\n").first.flatMap({ pid_t($0) }), pid > 0 else { return nil }
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let folder = withUnsafeBytes(of: info.pvi_cdir.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return Self.realPath(folder) == Self.realPath(dataDirectory.path) ? pid : nil
    }

    private static func realPath(_ path: String) -> String {
        guard let real = realpath(path, nil) else { return path }
        defer { free(real) }
        return String(cString: real)
    }

    /// PostgreSQL refuses to start if the number in an old lock file now belongs to another program.
    func clearStaleLocks() {
        for lock in [dataDirectory.appendingPathComponent("postmaster.pid"), socketDirectory.appendingPathComponent(".s.PGSQL.\(port).lock")]
        where livingServer(in: lock) == nil { try? FileManager.default.removeItem(at: lock) }
    }

    /// Really stops it: `fast` mode waits for whoever is running an external program, as in a `COPY
    /// … TO PROGRAM`.
    private func halt() throws {
        for mode in ["fast", "immediate"] where isRunning {
            _ = try? run("pg_ctl", ["stop", "-m", mode, "-w", "-t", "20", "-D", dataDirectory.path])
        }
        guard !isRunning else { throw Failure.command("pg_ctl stop", logFile.path) }
    }

    /// Stops the server and starts it again: a parameter like `shared_buffers` only reverts this way.
    func restart() throws {
        try halt()
        try launch()
    }

    /// Deletes the course cluster; the next `start` creates another. Everything on the server is lost.
    public func destroy() throws {
        try halt()
        try removeDataDirectory()
    }

    /// The only folder the app deletes is its own `pgdata`, with that folder's server stopped. If
    /// it's a link to somewhere else, only the link goes.
    func removeDataDirectory() throws {
        let folder = dataDirectory.standardizedFileURL
        let expected = socketDirectory.standardizedFileURL.deletingLastPathComponent().appendingPathComponent("pgdata")
        guard folder.path == expected.path, folder.pathComponents.count > 3, !isRunning else {
            throw Failure.command("rm", dataDirectory.path)
        }
        // `fileExists` would follow the link.
        guard (try? FileManager.default.attributesOfItem(atPath: folder.path)) != nil else { return }
        try FileManager.default.removeItem(at: folder)
    }
}
