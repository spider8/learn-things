import Foundation
import LearnCore
import Synchronization

/// A PostgreSQL only for the app: Homebrew's binary with its own data directory in
/// ~/Library/Application Support/LearnThings/sql. It listens only on a Unix socket, with no TCP
/// port.
public final class PostgresServer: Sendable {
    public let binDirectory: URL
    public let dataDirectory: URL
    public let socketDirectory: URL
    public let logFile: URL
    public let port: Int
    private let libpq: LibPQ
    /// One repair at a time: it stops and starts the server.
    let repairing = NSLock()
    /// Whether starting or repairing the server cost the parameters the learner set with ALTER SYSTEM.
    let droppedSettings = Mutex(false)

    public enum Failure: Error, LocalizedError {
        case noHomebrew
        case notInstalled
        /// `postgres` is there, but libpq didn't open (the path, and what `dlopen` said).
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

        /// What to paste into Terminal to fix it, when it is an installation.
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

    /// Creates the cluster if needed and starts the server. If a server for this directory is
    /// already up (the previous app quit without stopping it), reuses it. What a learner's script
    /// broke is repaired here (`ServerRepair`); an error means the only way out is to rebuild the
    /// cluster.
    public func start() throws {
        try FileManager.default.createDirectory(at: socketDirectory, withIntermediateDirectories: true)
        if !isInitialized {
            try removeDataDirectory()
            try initialize(dataDirectory)
        }
        if !isRunning {
            do { try launch() } catch {
                // An ALTER SYSTEM that only takes effect on restart can ask for what the server
                // cannot provide.
                if (try? clearSettings()) == true { try? launch() }
            }
        }
        try configure()
    }

    func initialize(_ directory: URL) throws {
        try run("initdb", [
            "-D", directory.path, "-U", "postgres", "--auth=trust", "-E", "UTF8",
            "--locale-provider=builtin", "--builtin-locale=C.UTF-8", "--no-instructions",
        ], what: "initdb")
    }

    /// Reloadable settings, applied also to a server that was already up. The guide was written on
    /// PGlite: no parallel workers, no JIT, and no autovacuum (statistics and the visibility map
    /// only change when an example asks). With the same environment, the plans come out the same as
    /// in the text. wal_keep_size holds the range of WAL that chapter 22 reads.
    static let settings: [(name: String, value: String)] = [
        ("autovacuum", "off"),
        ("jit", "off"),
        ("max_parallel_workers", "0"),
        ("max_parallel_workers_per_gather", "0"),
        ("wal_keep_size", "256MB"),
        // The guide says that lc_time, lc_numeric, and lc_monetary are C (chapters 3, 6, and 13);
        // without this, all three would come from the locale of the machine where initdb ran.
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

    func launch() throws {
        clearStaleLocks()
        if asksTooMuchMemory {
            let cleared = try clearSettings()
            guard cleared, !asksTooMuchMemory else { throw Failure.command("pg_ctl start", "shared_memory_size > \(Self.memoryLimit) MB") }
        }
        let options = [
            "-c listen_addresses=''",
            "-k '\(socketDirectory.path)'",
            "-p \(port)",
            "-c unix_socket_permissions=0700",
            "-c max_connections=40",
            "-c timezone=America/Sao_Paulo",
            "-c log_min_messages=warning",
        ].joined(separator: " ")
        let before = (try? FileManager.default.attributesOfItem(atPath: logFile.path)[.size] as? UInt64) ?? 0
        do {
            try run("pg_ctl", ["start", "-w", "-t", "60", "-D", dataDirectory.path, "-l", logFile.path, "-o", options], what: "pg_ctl start")
        } catch {
            // pg_ctl only says to look at the log; the reason is in what this attempt wrote there.
            let log = try? FileHandle(forReadingFrom: logFile)
            try? log?.seek(toOffset: before)
            guard let added = try? log?.readToEnd(), let reason = Self.reason(in: String(decoding: added, as: UTF8.self)) else { throw error }
            throw Failure.command("pg_ctl start", reason)
        }
    }

    /// The last FATAL or PANIC line, without the date and process. With none, everything: that is
    /// when `postgres` didn't even get to open the log.
    static func reason(in log: String) -> String? {
        for line in log.split(separator: "\n").reversed() {
            if let mark = line.range(of: "FATAL:") ?? line.range(of: "PANIC:") { return String(line[mark.lowerBound...]) }
        }
        let text = log.split(separator: "\n").joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    /// macOS lets PostgreSQL reserve far more memory than exists: with `shared_buffers = '7000GB'`
    /// it starts, and the whole Mac grinds to a halt, swapping to disk. `postgres` itself does the
    /// math without starting.
    private var asksTooMuchMemory: Bool {
        let answer = try? run("postgres", ["-D", dataDirectory.path, "-c", "max_connections=40", "-C", "shared_memory_size"])
        return (answer?.split(whereSeparator: \.isWhitespace).last.flatMap { Int($0) } ?? 0) > Self.memoryLimit
    }

    /// A quarter of the Mac's memory, in MB, which is what the documentation suggests for a dedicated server.
    static let memoryLimit = Int(ProcessInfo.processInfo.physicalMemory >> 20) / 4

    public var isRunning: Bool { serverPID != nil }

    public func stop() {
        guard isRunning else { return }
        _ = try? run("pg_ctl", ["stop", "-m", "fast", "-w", "-D", dataDirectory.path])
    }

    /// `options`: parameters that override those of the role, the database and the server.
    public func connect(database: String, applicationName: String = "Learn Things", options: [(String, String)] = []) throws -> PGConnection {
        try PGConnection(libpq, socketDirectory: socketDirectory.path, port: port, database: database, applicationName: applicationName, options: options)
    }

    @discardableResult
    func run(_ tool: String, _ args: [String], what: String? = nil, input: String? = nil) throws -> String {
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
