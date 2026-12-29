import Foundation
import JavaScriptCore
import LearnCore
import os

/// Um arquivo do aluno. `name` vira `user/<name>.ts` nas mensagens de erro.
public struct SourceFile: Hashable, Sendable {
    public let name: String
    public let code: String

    public init(name: String, code: String) {
        self.name = name
        self.code = code
    }
}

/// O arquivo de um aluno que entra no lugar da referência num laboratório: o código de um
/// checkpoint que passou em tudo, e os nomes que ele troca.
public struct MinePiece: Sendable, Hashable {
    public let file: SourceFile
    public let names: [String]
    /// O nome da peça na tela, para um aviso dizer qual parou.
    public let title: String?

    public init(file: SourceFile, names: [String], title: String? = nil) {
        self.file = file
        self.names = names
        self.title = title
    }
}

/// Erro que impede o código de rodar: sintaxe, ou exceção no topo do arquivo.
public struct CompileError: Error, Hashable, Sendable {
    public let file: String
    public let message: String
    /// Linha no código do aluno, contando de 1.
    public let line: Int?

    public init(file: String, message: String, line: Int?) {
        self.file = file
        self.message = message
        self.line = line
    }
}

/// O JavaScript do próprio app que não carregou: defeito do app, e não do aluno.
public enum EngineFailure: Error, CustomStringConvertible {
    /// O JavaScriptCore não criou um contexto, o que só acontece sem memória.
    case noContext
    case message(String)

    /// As telas põem o erro no meio de uma frase, sem ter como dizer em que idioma ela está.
    public var description: String {
        switch self {
        case .noContext: AppLanguage.current.t("JavaScriptCore could not create a context", "o JavaScriptCore não criou um contexto")
        case .message(let text): text
        }
    }
}

/// Um script do próprio app, em TypeScript. `name` aparece nas pilhas de exceção como `<name>.ts`.
public struct PieceScript: Sendable {
    public let name: String
    public let source: String

    public init(name: String, source: String) {
        self.name = name
        self.source = source
    }
}

/// Roda as peças em TypeScript no JavaScriptCore: tira os tipos com o sucrase, embrulha o arquivo
/// do aluno e roda os testes de um checkpoint com a peça dele e, à sombra, com a de referência.
///
/// Tudo passa por uma fila só, que também guarda o contexto do sucrase. Quem roda outra coisa com
/// as mesmas peças (a rede de bolso do TCP) usa `perform`, e lá dentro `strip`, `compiled`,
/// `exportedNames`, `wrap` e `compileError`.
public final class PieceRunner: @unchecked Sendable {
    /// Prazo de CPU de cada teste, só para a peça do aluno. O JavaScriptCore roda aqui sem JIT: com a
    /// referência, o teste mais pesado (a árvore de três níveis do Banco de dados) leva uns 250 ms, e
    /// mais que o dobro disso com a máquina cheia.
    public static let testTimeLimit: TimeInterval = 1

    private let sucrase: String
    /// As peças de referência, na ordem em que entram no contexto dos testes. O último script
    /// declara `var __reference`, com cada peça que o aluno pode trocar pelo nome.
    let references: [PieceScript]
    /// O harness dos testes, comum a todos os cursos de peças.
    let harness: PieceScript
    private let queue = DispatchQueue(label: "piece.runner", qos: .userInitiated)
    private var compiler: JSContext?
    private var cache: [String: String] = [:]
    private var names: [String]?
    /// Um por idioma: as telas dos checkpoints dividem as declarações já lidas.
    let completers = OSAllocatedUnfairLock<[AppLanguage: TypeScriptCompleter]>(initialState: [:])

    public init(sucrase: String, references: [PieceScript], harness: String) {
        self.sucrase = sucrase
        self.references = references
        self.harness = PieceScript(name: "harness", source: harness)
    }

    /// Roda `work` na fila do rodador, onde as funções de compilação podem ser chamadas.
    public func perform<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    // MARK: Compilação

    private func compilerContext() -> JSContext? {
        if let compiler { return compiler }
        guard let ctx = JSContext() else { return nil }
        ctx.evaluateScript("var self = this;")
        ctx.evaluateScript(sucrase)
        ctx.evaluateScript(LoopGuard.script)
        compiler = ctx
        return ctx
    }

    /// Tira os tipos. Só na fila do rodador.
    public func strip(_ file: SourceFile, language: AppLanguage) -> Result<String, CompileError> {
        guard let ctx = compilerContext() else {
            return .failure(CompileError(file: file.name, message: EngineFailure.noContext.description, line: nil))
        }
        ctx.exception = nil
        if let js = ctx.objectForKeyedSubscript("__tsStrip").call(withArguments: [file.code]),
           ctx.exception == nil, js.isString {
            return .success(js.toString())
        }
        let e = ctx.exception
        ctx.exception = nil
        let raw = e?.objectForKeyedSubscript("message")?.toString() ?? language.t("syntax error", "erro de sintaxe")
        let message = raw.replacingOccurrences(of: #"\s*\(\d+:\d+\)\s*$"#, with: "", options: .regularExpression)
        func number(_ value: JSValue?) -> Int? { value.flatMap { $0.isNumber ? Int($0.toInt32()) : nil } }
        let error = JavaScriptErrors.syntax(message, position: number(e?.objectForKeyedSubscript("pos")),
                                            line: number(e?.objectForKeyedSubscript("loc")?.objectForKeyedSubscript("line")),
                                            in: file.code, language: language)
        return .failure(CompileError(file: file.name, message: "SyntaxError: " + error.message, line: error.line))
    }

    /// O arquivo já sem tipos com um prazo em cada laço, para uma página do WebKit. Só na fila do rodador.
    func guardingLoops(_ js: String, piece: Int) -> String {
        guard let ctx = compilerContext() else { return js }
        ctx.exception = nil
        defer { ctx.exception = nil }
        guard let guarded = ctx.objectForKeyedSubscript("__guardLoops").call(withArguments: [js, piece]),
              ctx.exception == nil, guarded.isString else { return js }
        return guarded.toString()
    }

    /// Um script do próprio app sem os tipos. Ele só muda com o app: tira os tipos uma vez. Se não
    /// compila, é defeito de quem o escreveu, e a rodada falha com o erro em vez de derrubar o app.
    /// Só na fila do rodador.
    public func compiled(_ script: PieceScript) throws -> String {
        if let js = cache[script.name] { return js }
        switch strip(SourceFile(name: script.name, code: script.source), language: .en) {
        case .success(let js):
            cache[script.name] = js
            return js
        case .failure(let error):
            throw EngineFailure.message(AppLanguage.current.t(
                "\(script.name).ts failed to compile: \(error.message), line \(error.line ?? 0)",
                "o \(script.name).ts não compilou: \(error.message), linha \(error.line ?? 0)"))
        }
    }

    /// Avalia um script do app no contexto, com o nome dele nas pilhas de exceção.
    public func load(_ script: PieceScript, into context: JSContext) throws {
        context.evaluateScript(try compiled(script), withSourceURL: URL(string: script.name + ".ts"))
    }

    /// Os nomes que o arquivo do aluno devolve: as chaves de `__reference`. Só na fila do rodador.
    public func exportedNames() throws -> [String] {
        if let names { return names }
        guard let context = JSContext() else { throw EngineFailure.noContext }
        for script in references { try load(script, into: context) }
        let keys = context.evaluateScript("JSON.stringify(Object.keys(__reference))")?.toString()
        if let e = context.exception { throw EngineFailure.message(AppLanguage.current.t("the reference pieces failed to load: \(e)", "as peças de referência não carregaram: \(e)")) }
        guard let keys, let list = try? JSONDecoder().decode([String].self, from: Data(keys.utf8)) else {
            throw EngineFailure.message(AppLanguage.current.t("__reference does not list the pieces", "o __reference não lista as peças"))
        }
        names = list
        return list
    }

    /// O arquivo do aluno numa função que devolve tudo o que está no escopo dele com os nomes das
    /// peças; quem roda descarta o que for a própria referência. O cabeçalho fica na mesma linha
    /// que a linha 1 do aluno, para os números de linha baterem.
    public static func wrap(_ js: String, names: [String], console: String) -> String {
        let exports = names.map { "\($0):typeof \($0)===\"undefined\"?undefined:\($0)" }.joined(separator: ",")
        return "__user.push((function(){\"use strict\";const console=\(console);" + js + "\n;return{" + exports + "};})());"
    }

    /// Uma exceção no topo do arquivo do aluno, como erro de compilação.
    public static func compileError(_ e: JSValue, file: String, language: AppLanguage) -> CompileError {
        let line = e.objectForKeyedSubscript("line").flatMap { $0.isNumber ? Int($0.toInt32()) : nil }
        let name = e.objectForKeyedSubscript("name")?.toString() ?? "Error"
        let message = e.objectForKeyedSubscript("message")?.toString() ?? "\(e)"
        return CompileError(file: file, message: "\(name): \(JavaScriptErrors.engine(message, language: language))", line: line)
    }
}

public extension LearnResources {
    /// O harness dos testes das peças, o mesmo para todo curso de peças.
    static var pieceHarness: URL {
        root.appendingPathComponent("shared/js/harness.ts")
    }
}
