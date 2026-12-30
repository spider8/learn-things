import Foundation
import LearnCore

/// Um PostgreSQL só do app: o binário do Homebrew com um diretório de dados próprio em
/// ~/Library/Application Support/LearnThings/sql. Escuta apenas num socket Unix, sem porta TCP.
public final class PostgresServer: Sendable {
    public let binDirectory: URL
    public let dataDirectory: URL
    public let socketDirectory: URL
    public let logFile: URL
    public let port: Int
    private let libpq: LibPQ

    public enum Failure: Error, LocalizedError {
        case noHomebrew
        case notInstalled
        /// O `postgres` está lá, mas a libpq não abriu (o caminho, e o que o `dlopen` disse).
        case libpqMissing(String, String)
        case command(String, String)

        public var errorDescription: String? {
            let lang = AppLanguage.current
            switch self {
            case .noHomebrew:
                return lang.t(
                    "The course uses PostgreSQL 18 from Homebrew, and Homebrew isn't installed. In Terminal, install both with the copied command, then click Try Again.",
                    "O curso usa o PostgreSQL 18 do Homebrew, e o Homebrew não está instalado. No Terminal, instale os dois com o comando copiado e depois clique em Tentar de novo."
                )
            case .notInstalled:
                return lang.t(
                    "PostgreSQL 18 not found. Install it with brew install postgresql@18, then click Try Again.",
                    "PostgreSQL 18 não encontrado. Instale com brew install postgresql@18 e depois clique em Tentar de novo."
                )
            case .libpqMissing(let path, let reason):
                return lang.t(
                    "PostgreSQL 18 is installed, but its libpq didn't load from \(path) (\(reason)). Reinstall it with brew reinstall postgresql@18.",
                    "O PostgreSQL 18 está instalado, mas a libpq dele não carregou de \(path) (\(reason)). Reinstale com brew reinstall postgresql@18."
                )
            case .command(let what, let output):
                return lang.t("\(what) failed: \(output)", "\(what) falhou: \(output)")
            }
        }

        /// O que colar no Terminal para resolver, quando é uma instalação.
        public var command: String? {
            switch self {
            case .noHomebrew, .notInstalled: SystemTools.brewInstall("postgresql@18")
            case .libpqMissing, .command: nil
            }
        }
    }

    public static let candidates = [
        "/opt/homebrew/opt/postgresql@18/bin",
        "/usr/local/opt/postgresql@18/bin",
    ]

    public init(root: URL = PostgresServer.defaultRoot, port: Int = 54318) throws {
        guard let bin = Self.candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0 + "/postgres") }) else {
            throw SystemTools.hasHomebrew ? Failure.notInstalled : Failure.noHomebrew
        }
        binDirectory = URL(fileURLWithPath: bin)
        do {
            libpq = try LibPQ.load(LibPQ.path(forBin: binDirectory))
        } catch {
            throw Failure.libpqMissing(error.path, error.reason)
        }
        dataDirectory = root.appendingPathComponent("pgdata")
        socketDirectory = root.appendingPathComponent("run")
        logFile = root.appendingPathComponent("postgres.log")
        self.port = port
    }

    public static var defaultRoot: URL {
        LearnResources.supportDirectory(for: .sql)
    }

    public var version: String {
        (try? run("postgres", ["--version"]))?.split(separator: " ").dropFirst(2).first.map(String.init) ?? "18"
    }

    public var isInitialized: Bool {
        FileManager.default.fileExists(atPath: dataDirectory.appendingPathComponent("PG_VERSION").path)
    }

    /// Cria o cluster se preciso e sobe o servidor. Se um servidor deste diretório já estiver no
    /// ar (o app anterior fechou sem pará-lo), aproveita.
    public func start() throws {
        let fm = FileManager.default
        try fm.createDirectory(at: socketDirectory, withIntermediateDirectories: true)
        if !isInitialized {
            try? fm.removeItem(at: dataDirectory)
            try run("initdb", [
                "-D", dataDirectory.path, "-U", "postgres", "--auth=trust", "-E", "UTF8",
                "--locale-provider=builtin", "--builtin-locale=C.UTF-8", "--no-instructions",
            ], what: "initdb")
        }
        if !isRunning {
            do { try launch() } catch {
                // Um ALTER SYSTEM que só vale ao reiniciar pode pedir o que o servidor não consegue dar.
                guard try dropForeignSettings() else { throw error }
                try launch()
            }
        }
        try configure()
    }

    /// Tira do postgresql.auto.conf o que não é do app. Falso se não havia nada.
    private func dropForeignSettings() throws -> Bool {
        let file = dataDirectory.appendingPathComponent("postgresql.auto.conf")
        let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
        let own = lines.filter { line in
            let name = line.prefix { $0 != "=" }.trimmingCharacters(in: .whitespaces)
            return name.isEmpty || name.hasPrefix("#") || Self.settings.contains { $0.name == name }
        }
        guard own != lines else { return false }
        try own.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        return true
    }

    /// Ajustes recarregáveis, aplicados também a um servidor que já estava no ar. O guia foi
    /// escrito no PGlite: sem workers paralelos, sem JIT e sem autovacuum (estatísticas e visibility
    /// map só mudam quando um exemplo pede). Com o mesmo ambiente, os planos saem iguais aos do
    /// texto. wal_keep_size segura a faixa de WAL que o capítulo 22 lê.
    static let settings: [(name: String, value: String)] = [
        ("autovacuum", "off"),
        ("jit", "off"),
        ("max_parallel_workers", "0"),
        ("max_parallel_workers_per_gather", "0"),
        ("wal_keep_size", "256MB"),
        // O guia diz que lc_time, lc_numeric e lc_monetary são C (capítulos 3, 6 e 13); sem
        // isto, os três viriam do locale da máquina em que o initdb rodou.
        ("lc_time", "C"),
        ("lc_numeric", "C"),
        ("lc_monetary", "C"),
    ]

    private func configure() throws {
        let admin = try administrator()
        let list = Self.settings.map { "current_setting('\($0.name)')" }.joined(separator: ", ")
        let current = try admin.execNow("SELECT \(list)").result.rows.first ?? []
        guard current != Self.settings.map({ Optional($0.value) }) else { return }
        for (name, value) in Self.settings {
            try admin.execNow("ALTER SYSTEM SET \(name) = '\(value)'")
        }
        try admin.execNow("SELECT pg_reload_conf()")
    }

    private func launch() throws {
        let options = [
            "-c listen_addresses=''",
            "-k '\(socketDirectory.path)'",
            "-p \(port)",
            "-c unix_socket_permissions=0700",
            "-c max_connections=40",
            "-c timezone=America/Sao_Paulo",
            "-c log_min_messages=warning",
        ].joined(separator: " ")
        try run("pg_ctl", ["start", "-w", "-t", "60", "-D", dataDirectory.path, "-l", logFile.path, "-o", options], what: "pg_ctl start")
    }

    public var isRunning: Bool {
        (try? run("pg_ctl", ["status", "-D", dataDirectory.path])) != nil
    }

    public func stop() {
        _ = try? run("pg_ctl", ["stop", "-m", "fast", "-w", "-D", dataDirectory.path])
    }

    /// Apaga o cluster inteiro; o próximo start recria do zero.
    public func destroy() throws {
        stop()
        try? FileManager.default.removeItem(at: dataDirectory)
    }

    /// `options`: parâmetros que valem mais que os do papel, do banco e do servidor.
    public func connect(database: String, applicationName: String = "Learn Things", options: [(String, String)] = []) throws -> PGConnection {
        try PGConnection(libpq, socketDirectory: socketDirectory.path, port: port, database: database, applicationName: applicationName, options: options)
    }

    /// A conexão com que o app arruma o servidor. Ela tem de abrir e poder gravar mesmo depois de um ALTER ROLE do
    /// aluno no papel do app: SET de uma biblioteca que não existe, de `role` ou de `default_transaction_read_only`,
    /// e até NOLOGIN.
    func administrator(database: String = "postgres") throws -> PGConnection {
        let own = [("role", "none"), ("session_preload_libraries", ""), ("local_preload_libraries", ""), ("default_transaction_read_only", "off"),
                   ("default_transaction_isolation", "read committed"), ("statement_timeout", "0"), ("lock_timeout", "0"), ("transaction_timeout", "0"),
                   ("idle_session_timeout", "0"), ("idle_in_transaction_session_timeout", "0"), ("search_path", "\"$user\", public")]
        func open() throws -> PGConnection { try connect(database: database, applicationName: "Learn Things · admin", options: own) }
        do { return try open() } catch let e as PGError where e.message.contains("not permitted to log in") {
            // Sem ninguém que possa entrar, só o modo de usuário único, com o servidor parado.
            stop()
            try run("postgres", ["--single", "-D", dataDirectory.path, "postgres"], what: "postgres --single", input: "ALTER ROLE postgres LOGIN\n")
            try launch()
            return try open()
        }
    }

    @discardableResult
    private func run(_ tool: String, _ args: [String], what: String? = nil, input: String? = nil) throws -> String {
        let p = Process()
        p.executableURL = binDirectory.appendingPathComponent(tool)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["LC_ALL"] = "en_US.UTF-8"
        p.environment = env
        let out = Pipe()
        p.standardOutput = out
        p.standardError = out
        if let input {
            let pipe = Pipe()
            pipe.fileHandleForWriting.write(Data(input.utf8))
            try pipe.fileHandleForWriting.close()
            p.standardInput = pipe
        }
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard p.terminationStatus == 0 else {
            throw Failure.command(what ?? tool, text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return text
    }
}
