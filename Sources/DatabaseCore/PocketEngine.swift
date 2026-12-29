import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

public enum PocketOutcome: Sendable, Hashable {
    case result(CommandResult)
    /// O comando passou do prazo, provável laço infinito numa peça do aluno. O banco volta ao
    /// estado de antes do comando.
    case timeout
    /// A pessoa mandou parar. O banco também volta ao estado de antes.
    case stopped
    /// O motor falhou fora do comando: defeito do app, ou uma peça do aluno que nem carrega.
    case failed(String)
}

public enum PocketOpening: Sendable, Hashable {
    case opened
    /// Uma peça do aluno não compila ou lança exceção ao carregar; o banco segue com a referência.
    case compileFailed(CompileError)
    case failed(String)
}

/// O banco do laboratório Banco de bolso: um contexto do JavaScriptCore que vive entre um comando
/// e outro, com as peças de referência ou as do aluno. Divide a fila e o sucrase com os testes dos
/// checkpoints, e só é tocado dentro dela.
public final class PocketEngine: @unchecked Sendable {
    /// O prazo de um comando num banco vazio; `extraTime` o estica com o tamanho do trabalho.
    private let timeLimit: TimeInterval
    /// Quantas páginas o pager guarda na memória.
    public static let cachePages = 16

    public let pieces: PieceRunner
    /// O motor sem o laboratório, na ordem em que carrega: o núcleo, as peças, o SQL pronto, os
    /// comandos e o log dividido entre processos, e por fim a lista das peças que o aluno troca.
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

    /// Abre um banco novo sobre `bytes` (ou um arquivo vazio) e o `-wal` dele, se houver, com as
    /// peças do aluno em `mine` no lugar das de referência.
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
            // Uma peça que não carrega não leva o laboratório junto: ele segue com a referência.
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

    /// Carrega os arquivos do aluno e troca, pelo nome, as peças de referência pelas dele. Um
    /// `class` do topo de um script é uma variável do escopo global, e a atribuição de outro
    /// script a alcança: é assim que `Page` passa a ser a do aluno também dentro de `insertRow`.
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

    /// Roda um comando pela conexão `connection` ("A" ou "B"; a B só existe no modo WAL).
    /// O `stop` interrompe o comando no meio, ou antes de ele chegar à fila.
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

    /// Um `.fill` de 100 mil linhas ou um ALTER que regrava essa tabela passa dos 20 segundos num Mac
    /// lento sem laço nenhum. O prazo cresce com as linhas pedidas, a 1 ms cada, e, nos comandos que
    /// podem regravar uma tabela inteira, com as páginas do arquivo, a 250 ms cada.
    static func extraTime(for sql: String, pages: Int) -> TimeInterval {
        if let fill = sql.firstMatch(of: /^\s*\.fill\s+\S+\s+(\d[\d.,]*)/) { return min(Double(fill.1.filter(\.isNumber)) ?? 0, 100_000) / 1000 }
        guard sql.firstMatch(of: /^\s*(alter|create|update|delete)\b/.ignoresCase()) != nil else { return 0 }
        return min(Double(pages) / 4, 240)
    }

    public func overview() async -> FileOverview? { await decode("overview") }
    public func page(_ n: Int) async -> PageDetail? { await decode("page", [n]) }
    public func tree(_ root: Int) async -> TreeNode? { await decode("tree", [root]) }
    public func wal() async -> WalOverview? { await decode("wal") }

    // MARK: Queda de energia

    /// Roda o roteiro anotando cada operação de disco, com as peças em uso.
    public func crashRecord(_ scenario: CrashScenario, mode: JournalMode, language: AppLanguage) async -> CrashRecording? {
        await decode("crashRecord", [scenario.rawValue, mode.rawValue, language.rawValue])
    }

    /// A energia acaba depois de `point` operações do roteiro gravado.
    public func crashCut(_ point: Int, lose: Bool, torn: Bool, language: AppLanguage) async -> CrashVerdict? {
        await decode("crashCut", [point, lose, torn, language.rawValue])
    }

    /// Todo ponto de corte com cada escolha do disco, um ponto por vez: `progress` recebe a conta
    /// até ali.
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

    /// Os dois arquivos do último corte, para conferir com o SQLite.
    public func crashFiles() async -> (db: Data, wal: Data?)? {
        await pieces.perform {
            guard let ctx = self.context, let db = self.call("crashBytes", in: ctx).flatMap({ Self.data(of: $0, in: ctx) }) else { return nil }
            let wal = self.call("crashWAL", in: ctx).flatMap { $0.isNull ? nil : Self.data(of: $0, in: ctx) }
            return (db, wal)
        }
    }

    // MARK: Desafios

    public func challenge(_ id: ChallengeID, language: AppLanguage) async -> ChallengeResult? {
        await decode("challenge", [id.rawValue, language.rawValue], timeLimit: 120)
    }

    /// Quantas linhas cada tabela tem, contadas pelas peças em uso.
    public func counts() async -> [String: Int] { await decode("counts") ?? [:] }

    /// O arquivo inteiro, para gravar ou conferir com o SQLite.
    public func bytes() async -> Data? { await data("bytes") }

    /// O `-wal`, quando o banco está no modo WAL e o arquivo tem alguma coisa.
    public func walBytes() async -> Data? { await data("walBytes") }

    /// O banco e o `-wal` do mesmo momento.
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

    /// Chama uma função do laboratório e decodifica o JSON que ela devolve. Com as peças do aluno,
    /// uma delas pode não terminar: o prazo vale aqui também.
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

    // MARK: Bytes entre o Swift e o JavaScript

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
