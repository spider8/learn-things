import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// One run of the Two processes lab: a temporary folder with a database in WAL mode, this engine
/// attached to its files as one process, and `/usr/bin/sqlite3` as the other. The steps run one at
/// a time, in order; going back a step is starting another run and repeating the earlier ones, and
/// the same list of steps always gives the same result.
public final class ProcessSession: @unchecked Sendable {
    public let folder: URL
    public let database: URL
    public let version: String
    /// A learner's piece didn't load, and this engine runs with the reference.
    public let refused: CompileError?
    /// The pid of sqlite3 while it runs; `nil` after it exits.
    public var sqlitePID: Int32? { shell.ended ? nil : shell.pid }
    private let engine: PocketEngine
    private let files: SharedFiles
    private let shell: SQLiteShell
    private let language: AppLanguage

    public enum Failure: Error, CustomStringConvertible {
        case setup(String)

        public var description: String {
            switch self {
            case .setup(let detail): detail
            }
        }
    }

    private init(folder: URL, database: URL, version: String, refused: CompileError?, engine: PocketEngine, files: SharedFiles,
                 shell: SQLiteShell, language: AppLanguage) {
        self.folder = folder
        self.database = database
        self.version = version
        self.refused = refused
        self.engine = engine
        self.files = files
        self.shell = shell
        self.language = language
    }

    /// Writes the database of `setup` in a new folder and opens the two processes on it: this
    /// engine first (it zeroes the `-shm` and rebuilds the index), then sqlite3.
    public static func start(sources: DatabaseSources, setup: [String], mine: [MinePiece], language: AppLanguage) async throws -> ProcessSession {
        let engine = PocketEngine(sources: sources)
        var refused: CompileError?
        switch await engine.open(bytes: nil, mine: mine, language: language) {
        case .opened: break
        case .compileFailed(let error): refused = error
        case .failed(let message): throw Failure.setup(message)
        }
        for sql in setup {
            guard case .result(let result) = await engine.exec(sql, language: language), result.ok else {
                throw Failure.setup(language.t("the command that prepares the database failed: \(sql)", "o comando que prepara o banco falhou: \(sql)"))
            }
        }
        guard let bytes = await engine.bytes() else { throw Failure.setup(language.t("the database was not saved", "o banco não foi gravado")) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("dois-processos-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let database = folder.appendingPathComponent("shared.db")
        do {
            try bytes.write(to: database)
            let files = try SharedFiles(database: database)
            if let problem = await engine.attach(files, language: language) {
                files.close()
                throw Failure.setup(problem)
            }
            let shell = try SQLiteShell(database: database)
            let version = (try? shell.run("SELECT sqlite_version()"))?.first ?? ""
            return ProcessSession(folder: folder, database: database, version: version, refused: refused, engine: engine, files: files,
                                  shell: shell, language: language)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            if let failure = error as? SQLiteShell.Failure { throw Failure.setup(failure.text(language)) }
            throw error
        }
    }

    /// Runs a step in its process and reads the files afterwards.
    public func run(_ step: ProcessStep) async -> ProcessRecord {
        let output: ProcessOutput
        switch step.who {
        case .engine:
            output = await engine.processExec(step.sql, language: language)
        case .sqlite3:
            let shell = shell, language = language
            output = await Task.detached {
                do {
                    let lines = try shell.run(step.sql)
                    let errors = lines.filter { $0.hasPrefix("Error:") || $0.hasPrefix("Runtime error") || $0.hasPrefix("Parse error") }
                    return ProcessOutput(ok: errors.isEmpty, lines: lines.filter { !errors.contains($0) }, error: errors.first)
                } catch {
                    return ProcessOutput(ok: false, lines: [], error: (error as? SQLiteShell.Failure)?.text(language) ?? "\(error)")
                }
            }.value
        }
        return ProcessRecord(step: step, output: output, state: await state())
    }

    /// The `-shm` and the `-wal` now, with each process's locks.
    public func state() async -> SharedState? {
        guard var state = await engine.processState() else { return nil }
        let files = files
        state.locks = (SharedFiles.shmLocks...SharedFiles.deadMansSwitch).map {
            ShmLockState(byte: $0, ours: files.ours($0), theirs: files.theirs($0)?.lock)
        }
        return state
    }

    /// Closes sqlite3 (it doesn't delete the log: this process still holds the database's SHARED
    /// lock), then this engine, and deletes the folder.
    public func close() async {
        shell.close()
        await engine.detach(files)
        files.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

extension PocketEngine {
    /// Attaches the engine to the files in `files` as one process among others (`__proc` in
    /// `processes.ts`). Returns the problem, if any.
    func attach(_ files: SharedFiles, language: AppLanguage) async -> String? {
        await pieces.perform {
            guard let ctx = self.context, let watchdog = self.watchdog else { return language.t("the database is not open", "o banco não está aberto") }
            files.install(into: ctx)
            watchdog.arm(seconds: 20)
            self.process("open", in: ctx, [Self.cachePages])
            watchdog.disarm()
            if let e = ctx.exception {
                ctx.exception = nil
                let words = EngineErrors.text("\(e)", in: language)
                return language.t("the database failed to open: \(words)", "o banco não abriu: \(words)")
            }
            return watchdog.fired ? language.t("opening the database took too long", "abrir o banco passou do prazo") : nil
        }
    }

    func processExec(_ sql: String, language: AppLanguage) async -> ProcessOutput {
        await pieces.perform {
            guard let ctx = self.context, let watchdog = self.watchdog else {
                return ProcessOutput(ok: false, lines: [], error: language.t("the database is not open", "o banco não está aberto"))
            }
            watchdog.arm(seconds: 20)
            let value = self.process("exec", in: ctx, [sql, language.rawValue])
            watchdog.disarm()
            if watchdog.fired || ctx.exception != nil {
                let error = ctx.exception.map { EngineErrors.text("\($0)", in: language) }
                ctx.exception = nil
                // A piece that didn't finish may have left a lock behind: start again from scratch.
                self.process("close", in: ctx)
                self.process("open", in: ctx, [Self.cachePages])
                ctx.exception = nil
                return ProcessOutput(ok: false, lines: [], error: error ?? language.t("the command ran for too long and was stopped",
                                                                                       "o comando passou do prazo e foi interrompido"))
            }
            guard let text = value?.toString(), let output = try? JSONDecoder().decode(ProcessOutput.self, from: Data(text.utf8)) else {
                return ProcessOutput(ok: false, lines: [], error: language.t("the command result failed to decode", "o resultado do comando não decodifica"))
            }
            return output
        }
    }

    func processState() async -> SharedState? {
        await pieces.perform {
            guard let ctx = self.context, let text = self.process("state", in: ctx)?.toString() else { return nil }
            ctx.exception = nil
            return try? JSONDecoder().decode(SharedState.self, from: Data(text.utf8))
        }
    }

    func detach(_ files: SharedFiles) async {
        await pieces.perform {
            guard let ctx = self.context else { return }
            self.process("close", in: ctx)
            ctx.exception = nil
            files.uninstall(from: ctx)
            ctx.evaluateScript("__proc = undefined;")
            self.context = nil
        }
    }

    @discardableResult
    private func process(_ name: String, in ctx: JSContext, _ args: [Any] = []) -> JSValue? {
        ctx.objectForKeyedSubscript("__proc").objectForKeyedSubscript(name).call(withArguments: args)
    }
}
