import Foundation
import LearnCore
import JavaScriptCore

/// Os fontes do motor: o sucrase, para tirar os tipos, e a pilha e a rede em TypeScript.
public struct StackSources: Sendable {
    public let sucrase: String
    /// As peças de referência; o aluno pode ler depois de passar.
    public let stack: String
    /// As peças de referência do HTTP/1.1, que rodam em cima da pilha.
    public let http: String
    public let net: String
    /// O harness dos testes das peças.
    public let harness: String

    public static func load(from resources: URL) throws -> StackSources {
        let js = resources.appendingPathComponent("js")
        func read(_ name: String) throws -> String {
            try String(contentsOf: js.appendingPathComponent(name), encoding: .utf8)
        }
        return StackSources(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            stack: try read("stack.ts"),
            http: try read("http.ts"),
            net: try read("net.ts"),
            harness: try read("harness.ts")
        )
    }

    /// `Resources/tcp`: `js/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .tcp) }
}

/// Um arquivo do aluno. `name` vira `user/<name>.ts` nas mensagens de erro.
public struct SourceFile: Hashable, Sendable {
    public let name: String
    public let code: String

    public init(name: String, code: String) {
        self.name = name
        self.code = code
    }
}

/// Erro que impede o código de rodar: sintaxe, ou exceção no topo do arquivo.
public struct CompileError: Error, Hashable, Sendable {
    public let file: String
    public let message: String
    /// Linha no código do aluno, contando de 1.
    public let line: Int?
}

/// O JavaScript do próprio app que não carregou: defeito do app, e não do aluno.
enum EngineFailure: Error, CustomStringConvertible {
    /// O JavaScriptCore não criou um contexto, o que só acontece sem memória.
    case noContext
    case message(String)

    var description: String {
        switch self {
        case .noContext: "JavaScriptCore could not create a context"
        case .message(let text): text
        }
    }
}

public enum SimulationOutcome: Hashable, Sendable {
    case finished(Simulation)
    case compileFailed(CompileError)
    /// O JavaScript passou do prazo: provável laço infinito numa peça do aluno.
    case timeout
    /// O motor falhou fora da simulação. É defeito do app, não do aluno.
    case failed(String)
}

/// Roda o JavaScript do app no JavaScriptCore: a rede de bolso, com as peças do aluno no
/// lugar das de referência, e os testes de cada checkpoint.
///
/// Cada execução ganha um contexto novo, e o relógio da rede é virtual: o mesmo cenário com
/// o mesmo código dá sempre o mesmo registro. Um laço infinito é interrompido pelo watchdog.
public final class NetworkRunner: @unchecked Sendable {
    public static let timeLimit: TimeInterval = 5
    /// Prazo de cada teste de peça; com a referência, nenhum passa de alguns milissegundos.
    public static let testTimeLimit: TimeInterval = 1

    /// O que o arquivo do aluno devolve: tudo o que está no escopo dele com esses nomes.
    /// O motor descarta o que for a própria referência.
    static let exportedNames = [
        "ByteStream", "Reassembler", "wrap", "unwrap", "TCPReceiver", "TCPSender", "NetworkInterface", "Router",
        "parseRequestLine", "Headers", "RequestParser", "defaultHeaders", "ResponseWriter", "ChunkedBody", "HTTPConnection",
    ]

    private let sources: StackSources
    let queue = DispatchQueue(label: "tcp.runner", qos: .userInitiated)
    private var compiler: JSContext?
    private var engine: Engine?

    /// The app's own TypeScript, with types stripped.
    struct Engine {
        let stack: String
        let http: String
        let net: String
        let harness: String
    }

    public init(sources: StackSources) {
        self.sources = sources
    }

    /// `request` is the raw HTTP request for the `http-custom` scenario.
    public func run(scenario: String, files: [SourceFile] = [], language: AppLanguage = .en, request: String? = nil) async -> SimulationOutcome {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.execute(scenario: scenario, files: files, language: language, request: request))
            }
        }
    }

    /// Compiles only, to report syntax errors while editing.
    public func check(_ file: SourceFile, language: AppLanguage = .en) async -> CompileError? {
        await withCheckedContinuation { continuation in
            queue.async {
                if case .failure(let error) = self.strip(file, language: language) {
                    continuation.resume(returning: error)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    // MARK: Compilação

    private func compilerContext() -> JSContext? {
        if let compiler { return compiler }
        guard let ctx = JSContext() else { return nil }
        ctx.evaluateScript("var self = this;")
        ctx.evaluateScript(sources.sucrase)
        compiler = ctx
        return ctx
    }

    func strip(_ file: SourceFile, language: AppLanguage = .en) -> Result<String, CompileError> {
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
        let line = e?.objectForKeyedSubscript("loc")?.objectForKeyedSubscript("line")
        return .failure(CompileError(
            file: file.name,
            message: "SyntaxError: " + message,
            line: line.flatMap { $0.isNumber ? Int($0.toInt32()) : nil }
        ))
    }

    /// A referência e o motor só mudam com o app; tira os tipos uma vez.
    func engineSources() throws -> Engine {
        if let engine { return engine }
        let built = Engine(
            stack: try appSource("stack", sources.stack),
            http: try appSource("http", sources.http),
            net: try appSource("net", sources.net),
            harness: try appSource("harness", sources.harness)
        )
        engine = built
        return built
    }

    /// Código do próprio app: se não compila, é defeito de quem o escreveu, e a rodada falha
    /// com o erro em vez de derrubar o app.
    private func appSource(_ name: String, _ code: String) throws -> String {
        switch strip(SourceFile(name: name, code: code)) {
        case .success(let js): return js
        case .failure(let error): throw EngineFailure.message("\(name).ts failed to compile: \(error.message), line \(error.line ?? 0)")
        }
    }

    /// O cabeçalho fica na mesma linha que a linha 1 do aluno, para os números de linha baterem.
    static func wrap(_ js: String, console: String = "__net.console") -> String {
        let exports = exportedNames.map { "\($0):typeof \($0)===\"undefined\"?undefined:\($0)" }.joined(separator: ",")
        return "__user.push((function(){\"use strict\";const console=\(console);" + js + "\n;return{" + exports + "};})());"
    }

    // MARK: Execução

    private func execute(scenario: String, files: [SourceFile], language: AppLanguage, request: String?) -> SimulationOutcome {
        var programs: [(name: String, js: String)] = []
        for file in files {
            switch strip(file, language: language) {
            case .success(let js): programs.append((file.name, js))
            case .failure(let error): return .compileFailed(error)
            }
        }
        let engine: Engine
        do {
            engine = try engineSources()
        } catch {
            return .failed(language.t("the engine failed to load: \(error)", "o motor não carregou: \(error)"))
        }
        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failed(language.t("the engine failed to load: \(EngineFailure.noContext)", "o motor não carregou: \(EngineFailure.noContext)"))
        }
        let watchdog = Watchdog(context: context)
        watchdog.arm(seconds: Self.timeLimit)
        defer { watchdog.disarm() }

        context.evaluateScript(engine.stack, withSourceURL: URL(string: "stack.ts"))
        context.evaluateScript(engine.http, withSourceURL: URL(string: "http.ts"))
        context.evaluateScript(engine.net, withSourceURL: URL(string: "net.ts"))
        if let e = context.exception {
            return .failed(language.t("the engine failed to load: \(e)", "o motor não carregou: \(e)"))
        }
        context.evaluateScript("var __user = [];")

        for program in programs {
            context.evaluateScript(Self.wrap(program.js), withSourceURL: URL(string: "user/\(program.name).ts"))
            if watchdog.fired { return .timeout }
            if let e = context.exception {
                context.exception = nil
                return .compileFailed(Self.compileError(e, file: program.name))
            }
        }

        let run = context.objectForKeyedSubscript("__net").objectForKeyedSubscript("run")!
        let result = run.call(withArguments: [scenario, context.objectForKeyedSubscript("__user") as Any, language.rawValue, request ?? NSNull()])
        if watchdog.fired { return .timeout }
        if let e = context.exception {
            return .failed(language.t("the engine failed outside the simulation: \(e)", "o motor falhou fora da simulação: \(e)"))
        }
        guard let text = result?.toString(), let data = text.data(using: .utf8) else {
            return .failed(language.t("the engine did not return a simulation log", "o motor não devolveu o registro"))
        }
        do {
            return .finished(try JSONDecoder().decode(Simulation.self, from: data))
        } catch {
            return .failed(language.t("the simulation log failed to decode: \(error)", "o registro não decodifica: \(error)"))
        }
    }

    static func compileError(_ e: JSValue, file: String) -> CompileError {
        let line = e.objectForKeyedSubscript("line").flatMap { $0.isNumber ? Int($0.toInt32()) : nil }
        let name = e.objectForKeyedSubscript("name")?.toString() ?? "Error"
        let message = e.objectForKeyedSubscript("message")?.toString() ?? "\(e)"
        return CompileError(file: file, message: "\(name): \(message)", line: line)
    }
}
