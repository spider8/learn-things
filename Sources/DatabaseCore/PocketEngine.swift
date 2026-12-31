import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

public enum PocketOutcome: Sendable, Hashable {
    case result(CommandResult)
    /// The command went past the time limit, likely an infinite loop in a learner's piece. The
    /// database goes back to its state before the command.
    case timeout
    /// The person asked to stop. The database also goes back to its previous state.
    case stopped
    /// The engine failed outside the command: a bug in the app, or a learner's piece that doesn't even load.
    case failed(String)
}

public enum PocketOpening: Sendable, Hashable {
    case opened
    /// A learner's piece doesn't compile or throws on load; the database goes on with the reference.
    case compileFailed(CompileError)
    case failed(String)
}

/// The database of the Pocket database lab: a JavaScriptCore context that lives from one command to
/// the next, with the reference pieces or the learner's. It shares the queue and sucrase with the
/// checkpoint tests, and is only touched inside it.
public final class PocketEngine: @unchecked Sendable {
    /// The time limit of a command on an empty database; `extraTime` stretches it with the size of the work.
    private let timeLimit: TimeInterval
    /// How many pages the pager keeps in memory.
    public static let cachePages = 16

    public let pieces: PieceRunner
    /// The engine without the lab, in load order: the core, the pieces, the ready-made SQL, the
    /// commands and the log shared between processes, and finally the list of the pieces the
    /// learner replaces.
    private let engineScripts: [PieceScript]
    private let lab: PieceScript
    var context: JSContext?
    var watchdog: Watchdog?

    public init(sources: DatabaseSources, timeLimit: TimeInterval = 20) {
        self.timeLimit = timeLimit
        engineScripts = [
            PieceScript(name: "kernel", source: sources.kernel),
            PieceScript(name: "pieces", source: sources.pieces),
            PieceScript(name: "sql", source: sources.sql),
            PieceScript(name: "query", source: sources.query),
            PieceScript(name: "wal", source: sources.wal),
            PieceScript(name: "closer", source: sources.closer),
            PieceScript(name: "alter", source: sources.alter),
            PieceScript(name: "shm", source: sources.shm),
            PieceScript(name: "commands", source: sources.commands),
            PieceScript(name: "processes", source: sources.processes),
            PieceScript(name: "reference", source: sources.reference),
        ]
        lab = PieceScript(name: "lab", source: sources.lab)
        pieces = PieceRunner(sucrase: sources.sucrase, references: engineScripts, harness: sources.harness)
    }

    /// Opens a new database over `bytes` (or an empty file) and its `-wal`, if any, with the
    /// learner's pieces in `mine` in place of the reference ones.
    public func open(bytes: Data?, wal: Data? = nil, mine: [MinePiece], language: AppLanguage) async -> PocketOpening {
        await pieces.perform { self.load(bytes: bytes, wal: wal, mine: mine, language: language) }
    }

    private func load(bytes: Data?, wal: Data?, mine: [MinePiece], language: AppLanguage) -> PocketOpening {
        context = nil
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failed(language.t("the engine failed to load: \(EngineFailure.noContext)", "o motor não carregou: \(EngineFailure.noContext)"))
        }
        let watchdog = Watchdog(context: ctx)
        watchdog.arm(seconds: timeLimit)
        defer { watchdog.disarm() }
        do {
            for script in engineScripts + [lab] { try pieces.load(script, into: ctx) }
        } catch {
            let words = EngineErrors.text("\(error)", in: language)
            return .failed(language.t("the engine failed to load: \(words)", "o motor não carregou: \(words)"))
        }
        if let e = ctx.exception {
            let words = EngineErrors.text("\(e)", in: language)
            return .failed(language.t("the engine failed to load: \(words)", "o motor não carregou: \(words)"))
        }
        let words: @convention(block) (String, String) -> String = { EngineErrors.text($0, in: AppLanguage(rawValue: $1) ?? .en) }
        ctx.setObject(words, forKeyedSubscript: "__words" as NSString)

        if let refused = install(mine, into: ctx, watchdog: watchdog, language: language) {
            // A piece that doesn't load doesn't take the lab down with it: the lab goes on with the
            // reference.
            let reference = load(bytes: bytes, wal: wal, mine: [], language: language)
            return reference == .opened ? .compileFailed(refused) : reference
        }

        _ = call("open", in: ctx, [typedArray(bytes, in: ctx), typedArray(wal, in: ctx), Self.cachePages, language.rawValue])
        if watchdog.fired {
            return .failed(language.t("opening the database took too long", "abrir o banco passou do prazo"))
        }
        if let e = ctx.exception {
            ctx.exception = nil
            let words = EngineErrors.text("\(e)", in: language)
            return .failed(language.t("the database failed to open: \(words)", "o banco não abriu: \(words)"))
        }
        context = ctx
        self.watchdog = watchdog
        return .opened
    }

    /// Loads the learner's files and swaps, by name, the reference pieces for theirs. A top-level
    /// `class` in a script is a global scope variable, and an assignment from another script
    /// reaches it: that is how `Page` becomes the learner's inside `insertRow` too.
    private func install(_ mine: [MinePiece], into ctx: JSContext, watchdog: Watchdog, language: AppLanguage) -> CompileError? {
        guard !mine.isEmpty else { return nil }
        let names: [String]
        do { names = try pieces.exportedNames() } catch { return CompileError(file: "", message: "\(error)", line: nil) }
        ctx.evaluateScript("var __user = [];")
        for piece in mine {
            let js: String
            switch pieces.strip(piece.file, language: language) {
            case .success(let code): js = code
            case .failure(let error): return error
            }
            ctx.evaluateScript(PieceRunner.wrap(js, names: names, console: "{log(){},info(){},debug(){},warn(){},error(){}}"),
                               withSourceURL: URL(string: "user/\(piece.file.name).ts"))
            if watchdog.fired {
                return CompileError(file: piece.file.name, message: language.t("the file took too long to load", "o arquivo passou do prazo ao carregar"), line: nil)
            }
            if let e = ctx.exception {
                ctx.exception = nil
                return PieceRunner.compileError(e, file: piece.file.name, language: language)
            }
            let index = ctx.evaluateScript("__user.length - 1")!.toInt32()
            for name in piece.names where names.contains(name) {
                ctx.evaluateScript("if (typeof __user[\(index)].\(name) === 'function') \(name) = __user[\(index)].\(name);")
            }
        }
        return nil
    }

    /// Runs a command on connection `connection` ("A" or "B"; B only exists in WAL mode). `stop`
    /// interrupts the command midway, or before it reaches the queue.
    public func exec(_ sql: String, connection: String = "A", language: AppLanguage, stop: StopSignal? = nil) async -> PocketOutcome {
        await pieces.perform { self.run(sql, connection: connection, language: language, stop: stop) }
    }

    private func run(_ sql: String, connection: String, language: AppLanguage, stop: StopSignal?) -> PocketOutcome {
        guard let ctx = context, let watchdog else {
            return .failed(language.t("the database is not open", "o banco não está aberto"))
        }
        if stop?.isSet == true { return .stopped }
        let pages = Int(call("pageCount", in: ctx)?.toInt32() ?? 0)
        watchdog.arm(seconds: timeLimit + Self.extraTime(for: sql, pages: pages), stop: stop)
        let value = call("exec", in: ctx, [sql, language.rawValue, connection])
        watchdog.disarm()
        if watchdog.fired || watchdog.stopped {
            ctx.exception = nil
            _ = call("rollback", in: ctx)
            return watchdog.stopped ? .stopped : .timeout
        }
        if let e = ctx.exception {
            ctx.exception = nil
            _ = call("rollback", in: ctx)
            let words = EngineErrors.text("\(e)", in: language)
            return .failed(language.t("the engine failed outside the command: \(words)", "o motor falhou fora do comando: \(words)"))
        }
        guard let text = value?.toString(), let result = try? JSONDecoder().decode(CommandResult.self, from: Data(text.utf8)) else {
            return .failed(language.t("the command result failed to decode", "o resultado do comando não decodifica"))
        }
        return .result(result)
    }

    /// A `.fill` of 100 thousand rows or an ALTER that rewrites that table goes past 20 seconds on
    /// a slow Mac with no loop at all. The time limit grows with the rows requested, at 1 ms each,
    /// and, for commands that can rewrite a whole table, with the file's pages, at 250 ms each.
    static func extraTime(for sql: String, pages: Int) -> TimeInterval {
        if let fill = sql.firstMatch(of: /^\s*\.fill\s+\S+\s+(\d[\d.,]*)/) { return min(Double(fill.1.filter(\.isNumber)) ?? 0, 100_000) / 1000 }
        guard sql.firstMatch(of: /^\s*(alter|create|update|delete)\b/.ignoresCase()) != nil else { return 0 }
        return min(Double(pages) / 4, 240)
    }

    public func overview() async -> FileOverview? { await decode("overview") }
    public func page(_ n: Int) async -> PageDetail? { await decode("page", [n]) }
    public func tree(_ root: Int) async -> TreeNode? { await decode("tree", [root]) }
    public func wal() async -> WalOverview? { await decode("wal") }

    // MARK: Power failure

    /// Runs the script, recording every disk operation, with the pieces in use.
    public func crashRecord(_ scenario: CrashScenario, mode: JournalMode, language: AppLanguage) async -> CrashRecording? {
        await decode("crashRecord", [scenario.rawValue, mode.rawValue, language.rawValue])
    }

    /// The power goes out after `point` operations of the recorded script.
    public func crashCut(_ point: Int, lose: Bool, torn: Bool, language: AppLanguage) async -> CrashVerdict? {
        await decode("crashCut", [point, lose, torn, language.rawValue])
    }

    /// Every cut point with each of the disk's choices, one point at a time: `progress` receives
    /// the tally so far.
    public func crashAll(language: AppLanguage, progress: @MainActor @Sendable (CrashSummary) -> Void = { _ in }) async -> CrashSummary? {
        guard var sum: CrashSummary = await decode("crashAll", [0, language.rawValue]) else { return nil }
        await progress(sum)
        for point in 1..<max(sum.points, 1) {
            guard let next: CrashSummary = await decode("crashAll", [point, language.rawValue]) else { return nil }
            sum.add(next)
            await progress(sum)
        }
        return sum
    }

    /// The two files of the last cut, to check with SQLite.
    public func crashFiles() async -> (db: Data, wal: Data?)? {
        await pieces.perform {
            guard let ctx = self.context, let db = self.call("crashBytes", in: ctx).flatMap({ Self.data(of: $0, in: ctx) }) else { return nil }
            let wal = self.call("crashWAL", in: ctx).flatMap { $0.isNull ? nil : Self.data(of: $0, in: ctx) }
            return (db, wal)
        }
    }

    // MARK: Challenges

    public func challenge(_ id: ChallengeID, language: AppLanguage) async -> ChallengeResult? {
        await decode("challenge", [id.rawValue, language.rawValue], timeLimit: 120)
    }

    /// How many rows each table has, counted by the pieces in use.
    public func counts() async -> [String: Int] { await decode("counts") ?? [:] }

    /// The whole file, to save or check with SQLite.
    public func bytes() async -> Data? { await data("bytes") }

    /// The `-wal`, when the database is in WAL mode and the file has something in it.
    public func walBytes() async -> Data? { await data("walBytes") }

    /// The database and the `-wal` from the same moment.
    public func file() async -> PocketFile? {
        guard let database = await bytes() else { return nil }
        return PocketFile(database: database, wal: await walBytes())
    }

    private func data(_ name: String) async -> Data? {
        await pieces.perform {
            guard let ctx = self.context, let value = self.call(name, in: ctx), !value.isNull else { return nil }
            return Self.data(of: value, in: ctx)
        }
    }

    /// Calls a lab function and decodes the JSON it returns. With the learner's pieces, one of them
    /// may not finish: the time limit applies here too.
    private func decode<T: Decodable & Sendable>(_ name: String, _ args: [any Sendable] = [], timeLimit: TimeInterval? = nil) async -> T? {
        await pieces.perform {
            guard let ctx = self.context, let watchdog = self.watchdog else { return nil }
            watchdog.arm(seconds: timeLimit ?? self.timeLimit)
            let value = self.call(name, in: ctx, args.map { $0 as Any })
            watchdog.disarm()
            if watchdog.fired || ctx.exception != nil {
                ctx.exception = nil
                return nil
            }
            guard let text = value?.toString() else { return nil }
            return try? JSONDecoder().decode(T.self, from: Data(text.utf8))
        }
    }

    private func call(_ name: String, in ctx: JSContext, _ args: [Any] = []) -> JSValue? {
        ctx.objectForKeyedSubscript("__lab").objectForKeyedSubscript(name).call(withArguments: args)
    }

    // MARK: Bytes between Swift and JavaScript

    private func typedArray(_ data: Data?, in ctx: JSContext) -> JSValue {
        guard let data, !data.isEmpty else { return JSValue(nullIn: ctx) }
        var exception: JSValueRef?
        guard let array = JSObjectMakeTypedArray(ctx.jsGlobalContextRef, kJSTypedArrayTypeUint8Array, data.count, &exception),
              let pointer = JSObjectGetTypedArrayBytesPtr(ctx.jsGlobalContextRef, array, &exception) else {
            return JSValue(nullIn: ctx)
        }
        data.copyBytes(to: pointer.assumingMemoryBound(to: UInt8.self), count: data.count)
        return JSValue(jsValueRef: array, in: ctx)
    }

    private static func data(of value: JSValue, in ctx: JSContext) -> Data? {
        let ref = ctx.jsGlobalContextRef
        var exception: JSValueRef?
        guard let object = JSValueToObject(ref, value.jsValueRef, &exception),
              let pointer = JSObjectGetTypedArrayBytesPtr(ref, object, &exception) else { return nil }
        let count = JSObjectGetTypedArrayByteLength(ref, object, &exception)
        let offset = JSObjectGetTypedArrayByteOffset(ref, object, &exception)
        return Data(bytes: pointer.advanced(by: offset), count: count)
    }
}
