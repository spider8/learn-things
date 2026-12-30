import Foundation

/// O aluno é superusuário no servidor do curso, e pode deixá-lo num estado em que o app não entra mais: sem o banco
/// `postgres`, com o papel do app renomeado ou sem LOGIN, com um `pg_hba.conf` que recusa todo mundo. Cada degrau do
/// conserto pede mais que o anterior, e nenhum toca nos dados. O último recurso, `destroy`, só vem de um pedido.
extension PostgresServer {
    /// O banco em que o app entra para arrumar o servidor.
    static let home = "postgres"

    /// A conexão com que o app arruma o servidor. Ela tem de abrir e poder gravar mesmo depois de um ALTER ROLE do
    /// aluno no papel do app: SET de uma biblioteca que não existe, de `role` ou de `default_transaction_read_only`.
    /// O que nem assim abre é consertado antes.
    func administrator(database: String = home) throws -> PGConnection {
        if let c = try? enter(database) { return c }
        return try repairing.withLock {
            let admin = try enterRepairing()
            guard database != Self.home else { return admin }
            // Um banco que o DROP DATABASE deixou pela metade tem o limite em -2, e não volta.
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

    /// Do mais leve ao mais pesado. A mensagem do servidor não escolhe o degrau: ela muda com o `lc_messages`.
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

    /// O papel do app e o banco `postgres` como o initdb os deixou. São os números que não mudam (10 e 5), e o acesso
    /// é direto ao catálogo porque um papel não troca o próprio nome. Um comando por linha: é assim que o modo de
    /// usuário único lê.
    private static let catalogRepair = [
        "UPDATE pg_authid SET rolname = 'postgres_' || oid WHERE rolname = 'postgres' AND oid <> 10",
        "UPDATE pg_authid SET rolname = 'postgres', rolsuper = true, rolcanlogin = true WHERE oid = 10",
        "UPDATE pg_database SET datname = 'postgres' WHERE oid = 5 AND NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'postgres')",
        "UPDATE pg_database SET datallowconn = true WHERE datname = 'postgres'",
        // Falham quando ele existe, e é o que se quer. Os dois últimos são para quem apagou também os modelos do initdb:
        // para entrar, serve a cópia de qualquer banco.
        "CREATE DATABASE postgres TEMPLATE template0",
        "CREATE DATABASE postgres TEMPLATE template1",
        "CREATE DATABASE postgres TEMPLATE \(StoreDatabase.template) STRATEGY FILE_COPY",
    ]

    /// Os bancos em que dá para entrar quando falta o `postgres`.
    private static let otherDoors = ["template1", StoreDatabase.name, StoreDatabase.template, StoreDatabase.gradingName]

    private func repairFromInside() throws {
        for door in Self.otherDoors {
            guard let c = try? enter(door) else { continue }
            for command in Self.catalogRepair { _ = try? c.execNow(command) }
            return
        }
    }

    /// Sem ninguém que possa entrar, só o modo de usuário único, com o servidor parado: ele não confere papel, senha
    /// nem ALLOW_CONNECTIONS.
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
        // Um ALTER SYSTEM pode apontar o servidor para outros arquivos.
        try clearSettings()
        _ = try renewConfiguration()
        try repairAlone()
    }

    /// Os arquivos de configuração como o initdb os escreve: um `COPY … TO` alcança todos. Falso se já estavam assim.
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

    /// Esvazia o postgresql.auto.conf; os ajustes do app voltam em `configure`. Falso se só havia os dele.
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

    // MARK: O processo

    /// O servidor desta pasta, se está no ar. O número gravado no `postmaster.pid` não basta: depois de uma queda de
    /// energia ele pode ser de outro programa, que o `pg_ctl stop` encerraria. Quem trabalha nesta pasta é o servidor.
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

    /// O PostgreSQL recusa subir se o número de uma trava antiga é hoje o de outro programa.
    func clearStaleLocks() {
        for lock in [dataDirectory.appendingPathComponent("postmaster.pid"), socketDirectory.appendingPathComponent(".s.PGSQL.\(port).lock")]
        where livingServer(in: lock) == nil { try? FileManager.default.removeItem(at: lock) }
    }

    /// Para de verdade: o modo `fast` espera quem roda um programa de fora, como num `COPY … TO PROGRAM`.
    private func halt() throws {
        for mode in ["fast", "immediate"] where isRunning {
            _ = try? run("pg_ctl", ["stop", "-m", mode, "-w", "-t", "20", "-D", dataDirectory.path])
        }
        guard !isRunning else { throw Failure.command("pg_ctl stop", logFile.path) }
    }

    /// Para o servidor e sobe de novo: um parâmetro como `shared_buffers` só volta assim.
    func restart() throws {
        try halt()
        try launch()
    }

    /// Apaga o cluster do curso; o próximo `start` cria outro. Perde tudo o que há no servidor.
    public func destroy() throws {
        try halt()
        try removeDataDirectory()
    }

    /// A única pasta que o app apaga é a `pgdata` dele, com o servidor dela parado. Se ela for um atalho para outro
    /// lugar, só o atalho sai.
    func removeDataDirectory() throws {
        let folder = dataDirectory.standardizedFileURL
        let expected = socketDirectory.standardizedFileURL.deletingLastPathComponent().appendingPathComponent("pgdata")
        guard folder.path == expected.path, folder.pathComponents.count > 3, !isRunning else {
            throw Failure.command("rm", dataDirectory.path)
        }
        // `fileExists` seguiria o atalho.
        guard (try? FileManager.default.attributesOfItem(atPath: folder.path)) != nil else { return }
        try FileManager.default.removeItem(at: folder)
    }
}
