import Foundation
import JavaScriptCore
import LearnCore
import os

/// A learner's file. `name` becomes `user/<name>.ts` in error messages.
public struct SourceFile: Hashable, Sendable {
    public let name: String
    public let code: String

    public init(name: String, code: String) {
        self.name = name
        self.code = code
    }
}

/// A learner's file that takes the reference's place in a lab: the code of a checkpoint that passed
/// everything, and the names it replaces.
public struct MinePiece: Sendable, Hashable {
    public let file: SourceFile
    public let names: [String]
    /// The piece's name on screen, so a warning can say which one stopped.
    public let title: String?

    public init(file: SourceFile, names: [String], title: String? = nil) {
        self.file = file
        self.names = names
        self.title = title
    }
}

/// An error that keeps the code from running: syntax, or an exception at the top of the file.
public struct CompileError: Error, Hashable, Sendable {
    public let file: String
    public let message: String
    /// Line in the learner's code, counting from 1.
    public let line: Int?

    public init(file: String, message: String, line: Int?) {
        self.file = file
        self.message = message
        self.line = line
    }
}

/// The app's own JavaScript that didn't load: a defect in the app, not the learner's.
public enum EngineFailure: Error, CustomStringConvertible {
    /// JavaScriptCore didn't create a context, which only happens when out of memory.
    case noContext
    case message(String)

    /// The screens put the error in the middle of a sentence, with no way to say what language it's in.
    public var description: String {
        switch self {
        case .noContext: AppLanguage.current.t("JavaScriptCore could not create a context", "o JavaScriptCore não criou um contexto")
        case .message(let text): text
        }
    }
}

/// One of the app's own scripts, in TypeScript. `name` appears in exception stacks as `<name>.ts`.
public struct PieceScript: Sendable {
    public let name: String
    public let source: String

    public init(name: String, source: String) {
        self.name = name
        self.source = source
    }
}

/// Runs the TypeScript pieces on JavaScriptCore: strips the types with sucrase, wraps the learner's
/// file and runs a checkpoint's tests with their piece and, in the shadow, with the reference one.
///
/// Everything goes through a single queue, which also holds the sucrase context. Whoever runs
/// something else with the same pieces (TCP's pocket network) uses `perform`, and inside it
/// `strip`, `compiled`, `exportedNames`, `wrap` and `compileError`.
public final class PieceRunner: @unchecked Sendable {
    /// CPU time limit for each test, only for the learner's piece. JavaScriptCore runs here without
    /// a JIT: with the reference, the heaviest test (the three-level tree in the database course)
    /// takes about 250 ms, and more than twice that with a loaded machine.
    public static let testTimeLimit: TimeInterval = 1

    private let sucrase: String
    /// The reference pieces, in the order they enter the test context. The last script declares
    /// `var __reference`, with each piece the learner can replace by name.
    let references: [PieceScript]
    /// The test harness, shared by all piece courses.
    let harness: PieceScript
    private let queue = DispatchQueue(label: "piece.runner", qos: .userInitiated)
    private var compiler: JSContext?
    private var cache: [String: String] = [:]
    private var names: [String]?
    /// One per language: the checkpoint screens share the declarations already read.
    let completers = OSAllocatedUnfairLock<[AppLanguage: TypeScriptCompleter]>(initialState: [:])

    public init(sucrase: String, references: [PieceScript], harness: String) {
        self.sucrase = sucrase
        self.references = references
        self.harness = PieceScript(name: "harness", source: harness)
    }

    /// Runs `work` on the runner's queue, where the compile functions can be called.
    public func perform<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    // MARK: Compilation

    private func compilerContext() -> JSContext? {
        if let compiler { return compiler }
        guard let ctx = JSContext() else { return nil }
        ctx.evaluateScript("var self = this;")
        ctx.evaluateScript(sucrase)
        ctx.evaluateScript(LoopGuard.script)
        compiler = ctx
        return ctx
    }

    /// Strips the types. Only on the runner's queue.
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

    /// The file, already stripped of types, with a time limit on each loop, for a WebKit page. Only
    /// on the runner's queue.
    func guardingLoops(_ js: String, piece: Int) -> String {
        guard let ctx = compilerContext() else { return js }
        ctx.exception = nil
        defer { ctx.exception = nil }
        guard let guarded = ctx.objectForKeyedSubscript("__guardLoops").call(withArguments: [js, piece]),
              ctx.exception == nil, guarded.isString else { return js }
        return guarded.toString()
    }

    /// One of the app's own scripts without types. It only changes with the app: types are stripped
    /// once. If it doesn't compile, it's the author's bug, and the run fails with the error instead
    /// of crashing the app. Only on the runner's queue.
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

    /// Evaluates an app script in the context, with its name in exception stacks.
    public func load(_ script: PieceScript, into context: JSContext) throws {
        context.evaluateScript(try compiled(script), withSourceURL: URL(string: script.name + ".ts"))
    }

    /// The names the learner's file returns: the keys of `__reference`. Only on the runner's queue.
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

    /// The learner's file in a function that returns everything in its scope under the piece names;
    /// the caller discards whatever is the reference itself. The header sits on the same line as
    /// the learner's line 1, so line numbers match.
    public static func wrap(_ js: String, names: [String], console: String) -> String {
        let exports = names.map { "\($0):typeof \($0)===\"undefined\"?undefined:\($0)" }.joined(separator: ",")
        return "__user.push((function(){\"use strict\";const console=\(console);" + js + "\n;return{" + exports + "};})());"
    }

    /// An exception at the top of the learner's file, as a compile error.
    public static func compileError(_ e: JSValue, file: String, language: AppLanguage) -> CompileError {
        let line = e.objectForKeyedSubscript("line").flatMap { $0.isNumber ? Int($0.toInt32()) : nil }
        let name = e.objectForKeyedSubscript("name")?.toString() ?? "Error"
        let message = e.objectForKeyedSubscript("message")?.toString() ?? "\(e)"
        return CompileError(file: file, message: "\(name): \(JavaScriptErrors.engine(message, language: language))", line: line)
    }
}

public extension LearnResources {
    /// The piece test harness, the same for every piece course.
    static var pieceHarness: URL {
        root.appendingPathComponent("shared/js/harness.ts")
    }
}
