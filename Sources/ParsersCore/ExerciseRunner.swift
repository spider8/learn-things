import Foundation
import LearnCore
import JavaScriptCore

/// The pieces of JavaScript the original playground ran in a Web Worker.
public struct RuntimeSources: Sendable {
    public let shared: String
    public let runtime: String
    public let scanner: String
    public let harness: String
    public let sucrase: String
    /// The library in TypeScript and the type declarations, for reading.
    public let scannerTypeScript: String
    public let declarations: String

    /// The runtime is the same in both languages; the TypeScript library, with its comments, is translated.
    public static func load(for language: AppLanguage) throws -> RuntimeSources {
        func read(_ dir: URL, _ name: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }
        let js = ResourceLocator.jsDirectory
        let localized = ResourceLocator.directory(for: language)
        return RuntimeSources(
            shared: try read(js, "shared.js"),
            runtime: try read(js, "runtime.js"),
            scanner: try read(js, "scanner.js"),
            harness: try read(js, "harness.js"),
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            scannerTypeScript: try read(localized, "scanner.ts"),
            declarations: try read(localized, "scanner.d.ts")
        )
    }
}

/// An error that keeps the code from running: syntax, or the file doesn't compile.
public struct CompileError: Error, Hashable, Sendable {
    public let message: String
    /// Line in the learner's code, counting from 1.
    public let line: Int?
}

/// Why a run failed, in the format the playground's harness produces.
public struct RunError: Decodable, Hashable, Sendable {
    /// "parse" (ParseError), "runtime" (another exception) or "fatal" (loop, recursion, time).
    public let kind: String
    public let fatal: String?
    public let message: String
    public let rule: String?
    public let pos: Int?
    public let line: Int?
    public let name: String?

    static func timeout(language: AppLanguage) -> RunError {
        RunError(
            kind: "fatal", fatal: "timeout",
            message: language.t(
                "Timed out (2.5 s): likely an infinite loop. Check that every iteration of your while loop consumes something from the input.",
                "Tempo esgotado (2,5 s): provável laço infinito. Confira se cada volta do while consome alguma coisa da entrada."
            ),
            rule: nil, pos: nil, line: nil, name: nil
        )
    }

    static func skipped(language: AppLanguage) -> RunError {
        RunError(
            kind: "fatal", fatal: "skipped",
            message: language.t(
                "Skipped: earlier tests in this run timed out. Fix the infinite loop and run again.",
                "Não rodou: outros testes desta rodada esgotaram o tempo. Corrija o laço infinito e rode de novo."
            ),
            rule: nil, pos: nil, line: nil, name: nil
        )
    }
}

public struct TestOutcome: Hashable, Sendable {
    public let index: Int
    public let passed: Bool
    /// value, rejected, accepted, pos, runtime, fatal or parse.
    public let why: String?
    public let error: RunError?
    public let got: String?
    public let gotShort: String?
    public let milliseconds: Double
    public let logs: [String]
}

public enum SuiteEvent: Hashable, Sendable {
    case compileFailed(CompileError)
    case test(TestOutcome)
    case finished
}

/// A run of `parse(input)` with the trace of each rule's calls.
public struct TraceResult: Hashable, Sendable {
    public let ok: Bool
    public let milliseconds: Double
    public let logs: [String]
    public let ruleNames: [String]
    /// Events in the runtime's format: [1, rule, start, args, line] on entry, [0, end, value?] on
    /// exit and [2, end, message] on exit with an exception.
    public let events: [[JSONValue]]
    public let truncated: Bool
    public let got: String?
    public let error: RunError?
    public let compileError: CompileError?
    /// Error positions the result itself points to (recovery exercise).
    public let marks: [Int]
}

/// Runs the learner's code in JavaScriptCore, one test at a time, with a time limit.
///
/// Each program gets a new context, as the playground created a new Worker. An infinite loop is
/// interrupted by JavaScriptCore's watchdog; after that the context is discarded and the following
/// tests continue in a new context.
///
/// The watchdog depends on a private system function. So Swift also keeps time: the JavaScript runs
/// on its own queue and, if it doesn't return within the deadline plus some slack, the run ends
/// with "timed out" just the same. A run never gets stuck. Both deadlines are CPU time of the
/// JavaScript thread, which is what the watchdog measures.
public final class ExerciseRunner: @unchecked Sendable {
    public static let timeLimit: TimeInterval = 2.5
    /// How much CPU time Swift waits past the deadline before giving up on a context that didn't
    /// return.
    static let grace: TimeInterval = 1
    /// After this many timed-out tests, the remaining ones don't run: the same loop would make the
    /// whole run cost 2.5 s per test.
    static let maxTimeouts = 3

    private let sources: RuntimeSources
    private let language: AppLanguage
    private let usesWatchdog: Bool
    private let queue = DispatchQueue(label: "parsers.runner", qos: .userInitiated)
    private var compiler: JSContext?

    public convenience init(sources: RuntimeSources, language: AppLanguage) {
        self.init(sources: sources, language: language, usesWatchdog: true)
    }

    /// Without the watchdog, only Swift's deadline interrupts the wait. It exists for the tests.
    init(sources: RuntimeSources, language: AppLanguage, usesWatchdog: Bool) {
        self.sources = sources
        self.language = language
        self.usesWatchdog = usesWatchdog
    }

    // MARK: API

    public func suite(code: String, exercise: Exercise, tests: [ExerciseTest]? = nil) -> AsyncStream<SuiteEvent> {
        let tests = tests ?? exercise.tests
        let cancel = CancelFlag()
        return AsyncStream { continuation in
            continuation.onTermination = { _ in cancel.set() }
            queue.async {
                self.runSuite(code: code, exercise: exercise, tests: tests, cancel: cancel) { continuation.yield($0) }
                continuation.yield(.finished)
                continuation.finish()
            }
        }
    }

    public func trace(code: String, exercise: Exercise, input: String) async -> TraceResult {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.runTrace(code: code, exercise: exercise, input: input))
            }
        }
    }

    /// Compilation only (stripping the types and building the program), to show syntax errors.
    public func check(code: String, exercise: Exercise) async -> CompileError? {
        await withCheckedContinuation { continuation in
            queue.async {
                switch self.compile(code: code, exercise: exercise) {
                case .success: continuation.resume(returning: nil)
                case .failure(let error): continuation.resume(returning: error)
                }
            }
        }
    }

    // MARK: Compilation

    private struct Program {
        let source: String
        let offset: Int
        let userLines: Int
    }

    private func compilerContext() -> JSContext? {
        if let compiler { return compiler }
        guard let ctx = JSContext() else { return nil }
        ctx.evaluateScript("var self = this;")
        ctx.evaluateScript(sources.sucrase)
        ctx.evaluateScript(sources.shared)
        compiler = ctx
        return ctx
    }

    private func compile(code: String, exercise: Exercise) -> Result<Program, CompileError> {
        // JavaScriptCore only fails to create a context when out of memory.
        guard let ctx = compilerContext() else {
            return .failure(CompileError(message: language.t("JavaScriptCore could not start", "O JavaScriptCore não abriu"), line: nil))
        }
        ctx.exception = nil
        guard let strip = ctx.objectForKeyedSubscript("__tsStrip"),
              let stripped = strip.call(withArguments: [code]), ctx.exception == nil,
              let js = stripped.toString()
        else {
            let e = ctx.exception
            ctx.exception = nil
            let raw = e?.objectForKeyedSubscript("message")?.toString() ?? language.t("syntax error", "erro de sintaxe")
            let message = raw.replacingOccurrences(of: #"\s*\(\d+:\d+\)\s*$"#, with: "", options: .regularExpression)
            func number(_ value: JSValue?) -> Int? { value.flatMap { $0.isNumber ? Int($0.toInt32()) : nil } }
            let error = JavaScriptErrors.syntax(message, position: number(e?.objectForKeyedSubscript("pos")),
                                                line: number(e?.objectForKeyedSubscript("loc")?.objectForKeyedSubscript("line")),
                                                in: code, language: language)
            return .failure(CompileError(message: "SyntaxError: " + error.message, line: error.line))
        }

        let parts: [String: String] = [
            "shared": sources.shared, "runtime": sources.runtime,
            "scanner": sources.scanner, "harness": sources.harness,
        ]
        var ex: [String: String] = [:]
        if let p = exercise.prelude { ex["prelude"] = p }
        if let p = exercise.factoryPrelude { ex["fprelude"] = p }
        let built = ctx.objectForKeyedSubscript("__buildWorkerSrc").call(withArguments: [js, parts, ex])!
        return .success(Program(
            source: built.objectForKeyedSubscript("src").toString(),
            offset: Int(built.objectForKeyedSubscript("offset").toInt32()),
            userLines: Int(built.objectForKeyedSubscript("userLines").toInt32())
        ))
    }

    // MARK: Execution

    private static let sourceURL = URL(string: "parser.js")!

    /// Stands in for the Worker: `self.postMessage` stores the messages for Swift to read.
    private static let shim = """
    var self = this;
    self.location = { href: 'parser.js' };
    var __outbox = [];
    self.postMessage = function (m) { __outbox.push(m); };
    var performance = { now: function () { return __nowMs(); } };
    var __parseJSON = JSON.parse;
    function __send(json, marksField) {
      __outbox = [];
      self.onmessage({ data: __parseJSON(json) });
      var out = __outbox.map(function (m) {
        if (marksField && m.type === 'run') {
          var v = m.value;
          m.marks = v && Array.isArray(v[marksField]) ? v[marksField].filter(function (p) { return Number.isInteger(p); }) : [];
        }
        delete m.value;
        return m;
      });
      return JSON.stringify(out);
    }
    """

    private enum Reply {
        case messages([[String: Any]])
        /// The watchdog interrupted the JavaScript: the context died, but the thread came back.
        case interrupted
        /// The JavaScript didn't return even after the slack. Its thread is still stuck.
        case stuck
    }

    /// A JavaScriptCore context and the queue where everything about it happens.
    ///
    /// No `JSValue` of this context may be born on another thread: when released it asks for the
    /// virtual machine's lock, and if the JavaScript is stuck in a loop the thread releasing it
    /// (the runner's, when draining the autorelease pool) gets stuck with it.
    private final class Sandbox: @unchecked Sendable {
        private let context: JSContext
        private let watchdog: Watchdog?
        private let worker: DispatchQueue

        init(program: Program, language: AppLanguage, usesWatchdog: Bool, compileError: inout CompileError?) {
            let worker = DispatchQueue(label: "parsers.sandbox", qos: .userInitiated)
            let (context, error) = worker.sync {
                autoreleasepool { () -> (JSContext, CompileError?) in
                    let context = JSContext(virtualMachine: JSVirtualMachine())!
                    let start = DispatchTime.now().uptimeNanoseconds
                    let now: @convention(block) () -> Double = {
                        Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                    }
                    context.setObject(now, forKeyedSubscript: "__nowMs" as NSString)
                    context.evaluateScript("var __LANG = '\(language.rawValue)';\n" + ExerciseRunner.shim)
                    context.evaluateScript(program.source, withSourceURL: ExerciseRunner.sourceURL)
                    guard let e = context.exception else { return (context, nil) }
                    context.exception = nil
                    return (context, Self.compileError(e, program: program, language: language))
                }
            }
            self.worker = worker
            self.context = context
            watchdog = usesWatchdog ? Watchdog(context: context) : nil
            compileError = error
        }

        static func compileError(_ e: JSValue, program: Program, language: AppLanguage) -> CompileError {
            var line: Int?
            if let l = e.objectForKeyedSubscript("line"), l.isNumber { line = Int(l.toInt32()) - program.offset }
            var tail = false
            if let l = line, l > program.userLines { line = program.userLines; tail = true }
            if let l = line, l < 1 { line = nil }
            let name = e.objectForKeyedSubscript("name")?.toString() ?? "Error"
            let message = e.objectForKeyedSubscript("message")?.toString() ?? language.t("syntax error", "erro de sintaxe")
            let suffix = tail ? language.t(
                " (at end of code: missing a closing brace or parenthesis?)",
                " (no fim do código: falta fechar alguma chave ou parêntese?)"
            ) : ""
            return CompileError(message: "\(name): \(JavaScriptErrors.engine(message, language: language))\(suffix)", line: line)
        }

        /// Sends a message to the harness and waits for the reply up to the deadline plus the slack.
        func send(_ message: [String: Any], marksField: String?) -> Reply {
            guard let data = try? JSONSerialization.data(withJSONObject: message),
                  let json = String(data: data, encoding: .utf8)
            else { return .interrupted }
            let answer = Answer()
            let done = DispatchSemaphore(value: 0)
            worker.async { [self] in
                answer.begin()
                autoreleasepool { answer.set(call(json, marksField: marksField)) }
                done.signal()
            }
            // The watchdog cuts off after that much CPU time, not wall-clock time: with the machine
            // loaded, 2.5 s of CPU take well over 2.5 s. Measured on the clock, the slack ran out
            // before the watchdog and a loop it was still going to cut became "stuck", skipping the
            // following tests. The clock cap only applies if the CPU time can't be read.
            let budget = ExerciseRunner.timeLimit + ExerciseRunner.grace
            let ceiling = DispatchTime.now() + budget * 10
            while done.wait(timeout: .now() + .milliseconds(50)) == .timedOut {
                if answer.cpuUsed >= budget || DispatchTime.now() >= ceiling { return .stuck }
            }
            guard let text = answer.text, let data = text.data(using: .utf8),
                  let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            else { return .interrupted }
            return .messages(list)
        }

        /// The text the harness returned, or nil when the watchdog interrupted the run.
        private func call(_ json: String, marksField: String?) -> String? {
            watchdog?.arm(seconds: ExerciseRunner.timeLimit)
            defer { watchdog?.disarm() }
            let fn = context.objectForKeyedSubscript("__send")!
            let result = fn.call(withArguments: [json, marksField as Any])
            if context.exception != nil || watchdog?.fired == true {
                context.exception = nil
                return nil
            }
            return result?.toString()
        }
    }

    /// The harness's reply and the thread that computes it, to measure its CPU time.
    private final class Answer: @unchecked Sendable {
        private let lock = NSLock()
        private var value: String?
        private var thread: thread_act_t?
        private var cpuAtStart: TimeInterval = 0
        var text: String? { lock.withLock { value } }
        func set(_ text: String?) { lock.withLock { value = text } }

        /// On the JavaScript thread, before it starts.
        func begin() {
            let thread = pthread_mach_thread_np(pthread_self())
            let cpu = Self.cpuSeconds(thread) ?? 0
            lock.withLock {
                self.thread = thread
                cpuAtStart = cpu
            }
        }

        /// The CPU time the JavaScript has spent so far; zero before it starts.
        var cpuUsed: TimeInterval {
            lock.withLock {
                guard let thread, let now = Self.cpuSeconds(thread) else { return 0 }
                return now - cpuAtStart
            }
        }

        private static func cpuSeconds(_ thread: thread_act_t) -> TimeInterval? {
            var info = thread_basic_info()
            var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
            let status = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    thread_info(thread, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
                }
            }
            guard status == KERN_SUCCESS else { return nil }
            let user = TimeInterval(info.user_time.seconds) + TimeInterval(info.user_time.microseconds) / 1_000_000
            let system = TimeInterval(info.system_time.seconds) + TimeInterval(info.system_time.microseconds) / 1_000_000
            return user + system
        }
    }

    private func runSuite(code: String, exercise: Exercise, tests: [ExerciseTest], cancel: CancelFlag, emit: (SuiteEvent) -> Void) {
        let program: Program
        switch compile(code: code, exercise: exercise) {
        case .failure(let error): emit(.compileFailed(error)); return
        case .success(let p): program = p
        }
        let encodedTests: [[String: Any]]
        do {
            let data = try JSONEncoder().encode(tests)
            encodedTests = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] ?? []
        } catch {
            emit(.compileFailed(CompileError(
                message: language.t("Could not prepare tests: \(error)", "Não consegui preparar os testes: \(error)"),
                line: nil
            )))
            return
        }

        func fail(_ index: Int, _ error: RunError, milliseconds: Double) {
            emit(.test(TestOutcome(index: index, passed: false, why: "fatal", error: error, got: nil,
                                   gotShort: nil, milliseconds: milliseconds, logs: [])))
        }

        var sandbox: Sandbox?
        var timeouts = 0
        for (i, test) in encodedTests.enumerated() {
            if cancel.isSet { return }
            if sandbox == nil {
                var error: CompileError?
                sandbox = Sandbox(program: program, language: language, usesWatchdog: usesWatchdog, compileError: &error)
                if let error { emit(.compileFailed(error)); return }
            }
            let message: [String: Any] = ["type": "suite", "tests": [test], "from": i]
            let reply = sandbox!.send(message, marksField: nil)
            if case .messages(let replies) = reply {
                if let test = replies.first(where: { $0["type"] as? String == "test" }) {
                    emit(.test(outcome(test, index: i)))
                }
                continue
            }
            if cancel.isSet { return }
            fail(i, .timeout(language: language), milliseconds: Self.timeLimit * 1000)
            sandbox = nil
            timeouts += 1
            // Once stuck, each further test would leave another thread spinning; and three timeouts
            // already say what there is to say.
            var stuck = false
            if case .stuck = reply { stuck = true }
            if stuck || timeouts == Self.maxTimeouts {
                for rest in encodedTests.indices.dropFirst(i + 1) { fail(rest, .skipped(language: language), milliseconds: 0) }
                return
            }
        }
    }

    private func runTrace(code: String, exercise: Exercise, input: String) -> TraceResult {
        let program: Program
        switch compile(code: code, exercise: exercise) {
        case .failure(let error): return .failure(compile: error)
        case .success(let p): program = p
        }
        var compileError: CompileError?
        let sandbox = Sandbox(program: program, language: language, usesWatchdog: usesWatchdog, compileError: &compileError)
        if let compileError { return .failure(compile: compileError) }
        guard case .messages(let replies) = sandbox.send(["type": "run", "input": input], marksField: exercise.marksField),
              let reply = replies.first
        else { return .failure(run: .timeout(language: language)) }

        let events: [[JSONValue]] = (reply["events"] as? [[Any]] ?? []).map { $0.map(Self.json) }
        return TraceResult(
            ok: reply["ok"] as? Bool ?? false,
            milliseconds: reply["ms"] as? Double ?? 0,
            logs: reply["logs"] as? [String] ?? [],
            ruleNames: reply["names"] as? [String] ?? [],
            events: events,
            truncated: reply["truncated"] as? Bool ?? false,
            got: reply["got"] as? String,
            error: runError(reply["err"]),
            compileError: nil,
            marks: reply["marks"] as? [Int] ?? []
        )
    }

    // MARK: Conversions

    private func outcome(_ m: [String: Any], index: Int) -> TestOutcome {
        TestOutcome(
            index: index,
            passed: m["status"] as? String == "pass",
            why: m["why"] as? String,
            error: runError(m["err"]),
            got: m["got"] as? String,
            gotShort: m["gotShort"] as? String,
            milliseconds: m["ms"] as? Double ?? 0,
            logs: m["logs"] as? [String] ?? []
        )
    }

    private func runError(_ any: Any?) -> RunError? {
        guard let any, let data = try? JSONSerialization.data(withJSONObject: any),
              let error = try? JSONDecoder().decode(RunError.self, from: data) else { return nil }
        guard error.kind == "runtime" else { return error }
        return RunError(kind: error.kind, fatal: error.fatal, message: JavaScriptErrors.engine(error.message, language: language),
                        rule: error.rule, pos: error.pos, line: error.line, name: error.name)
    }

    private static func json(_ any: Any) -> JSONValue {
        switch any {
        case let n as NSNumber:
            return CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
        case let s as String: return .string(s)
        case let a as [Any]: return .array(a.map(json))
        case let o as [String: Any]: return .object(o.mapValues(json))
        default: return .null
        }
    }
}

extension TraceResult {
    static func failure(compile: CompileError) -> TraceResult {
        TraceResult(ok: false, milliseconds: 0, logs: [], ruleNames: [], events: [], truncated: false,
                    got: nil, error: nil, compileError: compile, marks: [])
    }

    static func failure(run: RunError) -> TraceResult {
        TraceResult(ok: false, milliseconds: 0, logs: [], ruleNames: [], events: [], truncated: false,
                    got: nil, error: run, compileError: nil, marks: [])
    }
}

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
