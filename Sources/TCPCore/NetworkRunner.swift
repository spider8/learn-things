import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// Os fontes do motor: o sucrase, para tirar os tipos, e a pilha e a rede em TypeScript.
public struct StackSources: Sendable {
    public let sucrase: String
    /// As peças de referência; o aluno pode ler depois de passar.
    public let stack: String
    /// As peças de referência do HTTP/1.1, que rodam em cima da pilha.
    public let http: String
    /// As peças de referência da parte opcional. A rede não as usa.
    public let beyond: String
    public let net: String
    /// A lista das peças que o aluno troca, em `__reference`.
    public let reference: String
    /// O harness dos testes das peças, comum aos cursos de peças.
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
            beyond: try read("beyond.ts"),
            net: try read("net.ts"),
            reference: try read("reference.ts"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/tcp`: `js/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .tcp) }
}

public enum SimulationOutcome: Hashable, Sendable {
    case finished(Simulation)
    case compileFailed(CompileError)
    /// O JavaScript passou do prazo: provável laço infinito numa peça do aluno, a que rodava na hora
    /// (nil quando o laço está fora dos métodos dela).
    case timeout(piece: String?)
    /// O motor falhou fora da simulação. É defeito do app, não do aluno.
    case failed(String)
}

/// Roda a rede de bolso no JavaScriptCore, com as peças do aluno no lugar das de referência.
/// Os testes de cada checkpoint rodam em `pieces`, com quem a rede divide a fila e o sucrase.
///
/// Cada execução ganha um contexto novo, e o relógio da rede é virtual: o mesmo cenário com
/// o mesmo código dá sempre o mesmo registro. Um laço infinito é interrompido pelo watchdog.
public final class NetworkRunner: Sendable {
    public static let timeLimit: TimeInterval = 5

    public let pieces: PieceRunner
    private let stack: PieceScript
    private let http: PieceScript
    private let net: PieceScript

    public init(sources: StackSources) {
        stack = PieceScript(name: "stack", source: sources.stack)
        http = PieceScript(name: "http", source: sources.http)
        net = PieceScript(name: "net", source: sources.net)
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [stack, http, PieceScript(name: "beyond", source: sources.beyond),
                                          PieceScript(name: "reference", source: sources.reference)],
                             harness: sources.harness)
    }

    /// `request` is the raw HTTP request for the `http-custom` scenario.
    public func run(scenario: String, files: [SourceFile] = [], language: AppLanguage = .en, request: String? = nil) async -> SimulationOutcome {
        await pieces.perform { self.execute(scenario: scenario, files: files, language: language, request: request) }
    }

    /// O que a tela diz de uma execução que passou do prazo.
    public static func timeoutMessage(piece: String?, language: AppLanguage) -> String {
        guard let piece else {
            return language.t(
                "The simulation ran past \(Int(timeLimit)) s. One of your pieces is probably in an infinite loop.",
                "A simulação passou de \(Int(timeLimit)) s. Provável laço infinito numa peça sua."
            )
        }
        return language.t(
            "The simulation ran past \(Int(timeLimit)) s and stopped inside \(piece). It is probably in an infinite loop.",
            "A simulação passou de \(Int(timeLimit)) s e parou dentro de \(piece). Provável laço infinito."
        )
    }

    private func execute(scenario: String, files: [SourceFile], language: AppLanguage, request: String?) -> SimulationOutcome {
        var programs: [(name: String, js: String)] = []
        for file in files {
            switch pieces.strip(file, language: language) {
            case .success(let js): programs.append((file.name, js))
            case .failure(let error): return .compileFailed(error)
            }
        }
        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failed(language.t("the engine failed to load: \(EngineFailure.noContext)", "o motor não carregou: \(EngineFailure.noContext)"))
        }
        let watchdog = Watchdog(context: context)
        watchdog.arm(seconds: Self.timeLimit)
        defer { watchdog.disarm() }

        let names: [String]
        do {
            names = try pieces.exportedNames()
            for script in [stack, http, net] { try pieces.load(script, into: context) }
        } catch {
            return .failed(language.t("the engine failed to load: \(error)", "o motor não carregou: \(error)"))
        }
        if let e = context.exception {
            return .failed(language.t("the engine failed to load: \(e)", "o motor não carregou: \(e)"))
        }
        context.evaluateScript("var __user = [];")

        for program in programs {
            context.evaluateScript(PieceRunner.wrap(program.js, names: names, console: "__net.console"), withSourceURL: URL(string: "user/\(program.name).ts"))
            if watchdog.fired { return .timeout(piece: nil) }
            if let e = context.exception {
                context.exception = nil
                return .compileFailed(PieceRunner.compileError(e, file: program.name, language: language))
            }
        }

        let net = context.objectForKeyedSubscript("__net")!
        let run = net.objectForKeyedSubscript("run")!
        let result = run.call(withArguments: [scenario, context.objectForKeyedSubscript("__user") as Any, language.rawValue, request ?? NSNull()])
        if watchdog.fired {
            let piece = net.objectForKeyedSubscript("running")?.objectForKeyedSubscript("piece")
            return .timeout(piece: piece.flatMap { $0.isString ? $0.toString() : nil })
        }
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
}
