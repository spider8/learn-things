import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// O arquivo de um aluno que entra no lugar da referência no laboratório: o código de um
/// checkpoint que passou em tudo, e os nomes que ele troca.
public struct MinePiece: Sendable, Hashable {
    public let file: SourceFile
    public let names: [String]

    public init(file: SourceFile, names: [String]) {
        self.file = file
        self.names = names
    }
}

public enum PocketOutcome: Sendable, Hashable {
    case result(CommandResult)
    /// O comando passou do prazo, provável laço infinito numa peça do aluno. O banco volta ao
    /// estado de antes do comando.
    case timeout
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
    /// Prazo de um comando. `.fill` com 100 mil linhas leva uns poucos segundos com a referência.
    private let timeLimit: TimeInterval
    /// Quantas páginas o pager guarda na memória.
    public static let cachePages = 16

    public let pieces: PieceRunner
    private let kernel: PieceScript
    private let piecesScript: PieceScript
    private let commands: PieceScript
    private let lab: PieceScript
    private var context: JSContext?
    private var watchdog: Watchdog?

    public init(sources: DatabaseSources, timeLimit: TimeInterval = 20) {
        self.timeLimit = timeLimit
        kernel = PieceScript(name: "kernel", source: sources.kernel)
        piecesScript = PieceScript(name: "pieces", source: sources.pieces)
        commands = PieceScript(name: "commands", source: sources.commands)
        lab = PieceScript(name: "lab", source: sources.lab)
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [kernel, piecesScript, PieceScript(name: "reference", source: sources.reference)],
                             harness: sources.harness)
    }

    /// Abre um banco novo sobre `bytes` (ou um arquivo vazio), com as peças do aluno em `mine` no
    /// lugar das de referência.
    public func open(bytes: Data?, mine: [MinePiece], language: AppLanguage) async -> PocketOpening {
        await pieces.perform { self.load(bytes: bytes, mine: mine, language: language) }
    }

    private func load(bytes: Data?, mine: [MinePiece], language: AppLanguage) -> PocketOpening {
        context = nil
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failed(language.t("the engine failed to load: \(EngineFailure.noContext)", "o motor não carregou: \(EngineFailure.noContext)"))
        }
        let watchdog = Watchdog(context: ctx)
        watchdog.arm(seconds: timeLimit)
        defer { watchdog.disarm() }
        do {
            for script in [kernel, piecesScript, commands, lab] { try pieces.load(script, into: ctx) }
        } catch {
            return .failed(language.t("the engine failed to load: \(error)", "o motor não carregou: \(error)"))
        }
        if let e = ctx.exception {
            return .failed(language.t("the engine failed to load: \(e)", "o motor não carregou: \(e)"))
        }

        if let refused = install(mine, into: ctx, watchdog: watchdog, language: language) {
            // Uma peça que não carrega não leva o laboratório junto: ele segue com a referência.
            let reference = load(bytes: bytes, mine: [], language: language)
            return reference == .opened ? .compileFailed(refused) : reference
        }

        _ = call("open", in: ctx, [typedArray(bytes, in: ctx), Self.cachePages])
        if watchdog.fired {
            return .failed(language.t("opening the database took too long", "abrir o banco passou do prazo"))
        }
        if let e = ctx.exception {
            ctx.exception = nil
            return .failed(language.t("the database failed to open: \(e)", "o banco não abriu: \(e)"))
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
                return PieceRunner.compileError(e, file: piece.file.name)
            }
            let index = ctx.evaluateScript("__user.length - 1")!.toInt32()
            for name in piece.names where names.contains(name) {
                ctx.evaluateScript("if (typeof __user[\(index)].\(name) === 'function') \(name) = __user[\(index)].\(name);")
            }
        }
        return nil
    }

    public func exec(_ sql: String, language: AppLanguage) async -> PocketOutcome {
        await pieces.perform { self.run(sql, language: language) }
    }

    private func run(_ sql: String, language: AppLanguage) -> PocketOutcome {
        guard let ctx = context, let watchdog else {
            return .failed(language.t("the database is not open", "o banco não está aberto"))
        }
        watchdog.arm(seconds: timeLimit)
        let value = call("exec", in: ctx, [sql, language.rawValue])
        watchdog.disarm()
        if watchdog.fired {
            ctx.exception = nil
            _ = call("rollback", in: ctx)
            return .timeout
        }
        if let e = ctx.exception {
            ctx.exception = nil
            _ = call("rollback", in: ctx)
            return .failed(language.t("the engine failed outside the command: \(e)", "o motor falhou fora do comando: \(e)"))
        }
        guard let text = value?.toString(), let result = try? JSONDecoder().decode(CommandResult.self, from: Data(text.utf8)) else {
            return .failed(language.t("the command result failed to decode", "o resultado do comando não decodifica"))
        }
        return .result(result)
    }

    public func overview() async -> FileOverview? { await decode("overview") }
    public func page(_ n: Int) async -> PageDetail? { await decode("page", [n]) }
    public func tree(_ root: Int) async -> TreeNode? { await decode("tree", [root]) }

    /// Quantas linhas cada tabela tem, contadas pelas peças em uso.
    public func counts() async -> [String: Int] { await decode("counts") ?? [:] }

    /// O arquivo inteiro, para gravar ou conferir com o SQLite.
    public func bytes() async -> Data? {
        await pieces.perform {
            guard let ctx = self.context, let value = self.call("bytes", in: ctx) else { return nil }
            return Self.data(of: value, in: ctx)
        }
    }

    private func decode<T: Decodable & Sendable>(_ name: String, _ args: [Int] = []) async -> T? {
        await pieces.perform {
            guard let ctx = self.context else { return nil }
            let value = self.call(name, in: ctx, args)
            if ctx.exception != nil {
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
