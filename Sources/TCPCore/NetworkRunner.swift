import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// The engine's sources: sucrase, to strip the types, and the stack and the network in TypeScript.
public struct StackSources: Sendable {
    public let sucrase: String
    /// The reference pieces; the learner can read them after passing.
    public let stack: String
    /// The HTTP/1.1 reference pieces, which run on top of the stack.
    public let http: String
    /// The reference pieces below TCP: bits, protocols in bytes, and the card's driver.
    public let bits: String
    public let wire: String
    public let driver: String
    /// The optional part's reference pieces. The network doesn't use them.
    public let beyond: String
    public let net: String
    /// The full path, from the driver to HTTP, on top of `net`.
    public let path: String
    /// The list of the pieces the learner swaps, in `__reference`.
    public let reference: String
    /// The piece tests' harness, shared by the courses with pieces.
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
            bits: try read("bits.ts"),
            wire: try read("wire.ts"),
            driver: try read("driver.ts"),
            beyond: try read("beyond.ts"),
            net: try read("net.ts"),
            path: try read("path.ts"),
            reference: try read("reference.ts"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/tcp`: `js/` and one folder per language.
    public static var resourceDirectory: URL { LearnResources.directory(for: .tcp) }
}

public typealias SimulationOutcome = EngineOutcome<Simulation>
public typealias PathOutcome = EngineOutcome<PathRun>

public enum EngineOutcome<Run: Hashable & Sendable>: Hashable, Sendable {
    case finished(Run)
    case compileFailed(CompileError)
    /// The JavaScript exceeded its time limit: probably an infinite loop in a learner's piece, the
    /// one running at the time (nil when the loop is outside its methods).
    case timeout(piece: String?)
    /// The engine failed outside the simulation. It's a bug in the app, not the learner's.
    case failed(String)
}

/// Runs the pocket network on JavaScriptCore, with the learner's pieces in place of the reference
/// ones. Each checkpoint's tests run on `pieces`, with which the network shares the queue and
/// sucrase.
///
/// Each run gets a new context, and the network clock is virtual: the same scenario with the same
/// code always gives the same log. An infinite loop is interrupted by the watchdog.
public final class NetworkRunner: Sendable {
    public static let timeLimit: TimeInterval = 5

    public let pieces: PieceRunner
    private let stack: PieceScript
    private let http: PieceScript
    private let net: PieceScript
    /// What the full path loads besides the pocket network: the layers below TCP, before `net`.
    private let lower: [PieceScript]
    private let path: PieceScript

    public init(sources: StackSources) {
        stack = PieceScript(name: "stack", source: sources.stack)
        http = PieceScript(name: "http", source: sources.http)
        net = PieceScript(name: "net", source: sources.net)
        path = PieceScript(name: "path", source: sources.path)
        lower = [PieceScript(name: "bits", source: sources.bits), PieceScript(name: "wire", source: sources.wire),
                 PieceScript(name: "driver", source: sources.driver)]
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [stack, http] + lower + [PieceScript(name: "beyond", source: sources.beyond),
                                          PieceScript(name: "reference", source: sources.reference)],
                             harness: sources.harness)
    }

    /// `request` is the raw HTTP request for the `http-custom` scenario.
    public func run(scenario: String, files: [SourceFile] = [], language: AppLanguage = .en, request: String? = nil) async -> SimulationOutcome {
        await pieces.perform {
            self.execute(files: files, language: language, scripts: [self.stack, self.http, self.net], engine: "__net") {
                [scenario, $0, language.rawValue, request ?? NSNull()]
            }
        }
    }

    /// The full path: the scenario crosses every layer of ana's computer, from the driver to the application.
    public func runPath(_ scenario: PathScenario, faults: Set<PathFault> = [], files: [SourceFile] = [], language: AppLanguage) async -> PathOutcome {
        await pieces.perform {
            self.execute(files: files, language: language, scripts: [self.stack, self.http] + self.lower + [self.net, self.path], engine: "__path") {
                [scenario.rawValue, $0, language.rawValue, PathFault.allCases.filter(faults.contains).map(\.rawValue).joined(separator: ",")]
            }
        }
    }

    /// What the screen says about a run that exceeded its time limit.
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

    /// Loads the scripts and the student's files into a new context, and calls `run` of the engine.
    private func execute<Run: Decodable & Hashable & Sendable>(files: [SourceFile], language: AppLanguage, scripts: [PieceScript], engine: String,
                                         arguments: (JSValue) -> [Any]) -> EngineOutcome<Run> {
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
            for script in scripts { try pieces.load(script, into: context) }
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

        let engine = context.objectForKeyedSubscript(engine)!
        let run = engine.objectForKeyedSubscript("run")!
        let result = run.call(withArguments: arguments(context.objectForKeyedSubscript("__user")))
        if watchdog.fired {
            let piece = engine.objectForKeyedSubscript("running")?.objectForKeyedSubscript("piece")
            return .timeout(piece: piece.flatMap { $0.isString ? $0.toString() : nil })
        }
        if let e = context.exception {
            return .failed(language.t("the engine failed outside the simulation: \(e)", "o motor falhou fora da simulação: \(e)"))
        }
        guard let text = result?.toString(), let data = text.data(using: .utf8) else {
            return .failed(language.t("the engine did not return a simulation log", "o motor não devolveu o registro"))
        }
        do {
            return .finished(try JSONDecoder().decode(Run.self, from: data))
        } catch {
            return .failed(language.t("the simulation log failed to decode: \(error)", "o registro não decodifica: \(error)"))
        }
    }
}
