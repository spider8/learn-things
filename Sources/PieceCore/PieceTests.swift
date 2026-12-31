import Foundation
import LearnCore
import JavaScriptCore

/// A test step: an action on the piece or a check.
public struct TestStep: Hashable, Sendable, Decodable {
    public enum Kind: String, Sendable, Decodable {
        case action = "do"
        case check = "expect"
    }

    public let kind: Kind
    public let label: String
    public let ok: Bool
    public let expected: String?
    public let actual: String?
    /// When the failed check compares lists of texts (a tree, a drawing), one item per line. In one
    /// that passed, only `actualLines`, and only when the list is a tree.
    public let expectedLines: [String]?
    public let actualLines: [String]?
    /// The exception the piece threw at this step.
    public private(set) var error: String?
    public let at: Location?
    /// The built-in function where the exception arose, when it was not in the learner's code.
    public let within: String?
    /// The state after the step, with the learner's piece and with the reference, for the screen to
    /// compare. The snapshot's shape is free in the harness: each course reads its own (the
    /// Reassembler's tape, in TCP).
    public let snap: JSONValue?
    public let ref: JSONValue?

    public struct Location: Hashable, Sendable, Decodable {
        public let file: String
        public let line: Int
        public let column: Int
    }

    /// The same step with the JavaScriptCore exception, which comes in English, in the app's
    /// language, and with the ready-made function where it arose. The snippet the engine quotes is
    /// from that function's code, which the learner doesn't see.
    func inWords(of language: AppLanguage) -> TestStep {
        guard let error, let colon = error.firstRange(of: ": ") else { return self }
        var message = String(error[colon.upperBound...])
        if within != nil { message.replace(/\ \(evaluating '.*'\)$/.dotMatchesNewlines(), with: "") }
        var step = self
        let words = JavaScriptErrors.engine(message, language: language)
        step.error = error[..<colon.upperBound] + (within == nil ? words : ReadyMessages.text(words, in: language))
        if let within {
            step.error? += "\n" + language.t(
                "It happened inside \(within), a ready-made function: check the values that reach it.",
                "Foi dentro de \(within), uma função pronta: confira os valores que chegam a ela."
            )
        }
        return step
    }

    /// The two line lists and where they diverge.
    public var difference: LineDifference? {
        guard let expectedLines, let actualLines else { return nil }
        return LineDifference(expected: expectedLines, actual: actualLines)
    }
}

public struct LineDifference: Hashable, Sendable {
    public let expected: [String]
    public let actual: [String]
    /// The first differing line, counted from 0. When one list is the start of the other, it's the
    /// first one missing from it.
    public let first: Int

    init(expected: [String], actual: [String]) {
        self.expected = expected
        self.actual = actual
        first = zip(expected, actual).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? min(expected.count, actual.count)
    }

    /// The lines that fit on screen: in a long list, only those near the difference.
    public func shown(of lines: [String], limit: Int = 16) -> Range<Int> {
        let longest = max(expected.count, actual.count)
        let start = longest <= limit ? 0 : max(0, min(first - 5, longest - limit))
        return min(start, lines.count)..<min(start + limit, lines.count)
    }
}

public struct TestResult: Hashable, Sendable, Identifiable {
    public enum Outcome: Hashable, Sendable {
        case passed, failed
        /// Ran past the time limit: probably an infinite loop.
        case timedOut
    }

    public let index: Int
    public let name: String
    public let outcome: Outcome
    public let steps: [TestStep]
    public let logs: [String]

    public var id: Int { index }
    public var passed: Bool { outcome == .passed }
    public var firstFailure: TestStep? { steps.first { !$0.ok } }
}

public enum SuiteOutcome: Hashable, Sendable {
    case ran([TestResult])
    case compileFailed(CompileError)
    /// The harness failed outside a test. It's a defect in the app, not the learner's.
    case failed(String)
}

extension PieceRunner {
    /// Runs a checkpoint's tests with the learner's piece; the other pieces are the reference ones.
    public func test(_ checkpoint: Checkpoint, code: String, language: AppLanguage) async -> SuiteOutcome {
        await perform { self.executeTests(checkpoint, code: code, language: language) }
    }

    /// The test names, so the list shows up before the first run.
    public func testNames(_ checkpoint: Checkpoint, language: AppLanguage) async -> [String] {
        await perform {
            (try? self.testContext(checkpoint, user: nil, language: language).context)
                .flatMap { $0.evaluateScript("__tests.names()")?.toString() }
                .flatMap { try? JSONDecoder().decode([String].self, from: Data($0.utf8)) } ?? []
        }
    }

    private struct LoadFailure: Error {
        let outcome: SuiteOutcome
    }

    /// A context with the reference pieces, the harness, the tests and, if any, the learner's file.
    private func testContext(_ checkpoint: Checkpoint, user: String?, language: AppLanguage) throws -> (context: JSContext, watchdog: Watchdog) {
        let tests: String
        switch strip(SourceFile(name: "tests-\(checkpoint.id)", code: checkpoint.tests), language: language) {
        case .success(let js): tests = js
        case .failure(let error):
            throw LoadFailure(outcome: .failed(language.t(
                "tests for \(checkpoint.id) failed to compile: \(error.message)",
                "os testes de \(checkpoint.id) não compilam: \(error.message)"
            )))
        }
        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else { throw EngineFailure.noContext }
        let watchdog = Watchdog(context: context)
        for script in references + [harness] { try load(script, into: context) }
        context.objectForKeyedSubscript("__tests")?.objectForKeyedSubscript("setLang")?.call(withArguments: [language.rawValue])
        context.evaluateScript("(function(){" + tests + "\n})();", withSourceURL: URL(string: "tests.ts"))
        if let e = context.exception {
            throw LoadFailure(outcome: .failed(language.t(
                "tests for \(checkpoint.id) failed to load: \(e)",
                "os testes de \(checkpoint.id) não carregaram: \(e)"
            )))
        }
        context.evaluateScript("var __user = [];")

        if let user {
            let names = try exportedNames()
            watchdog.arm(seconds: Self.testTimeLimit)
            context.evaluateScript(Self.wrap(user, names: names, console: "__tests.console"), withSourceURL: URL(string: "user/\(checkpoint.id).ts"))
            watchdog.disarm()
            if watchdog.fired {
                throw LoadFailure(outcome: .compileFailed(CompileError(
                    file: checkpoint.id,
                    message: language.t(
                        "The file did not finish loading: there is an infinite loop outside functions.",
                        "O arquivo não terminou de carregar: há um laço sem fim fora das funções."
                    ),
                    line: nil
                )))
            }
            if let e = context.exception {
                throw LoadFailure(outcome: .compileFailed(Self.compileError(e, file: checkpoint.id, language: language)))
            }
        }
        return (context, watchdog)
    }

    private func executeTests(_ checkpoint: Checkpoint, code: String, language: AppLanguage) -> SuiteOutcome {
        let user: String
        switch strip(SourceFile(name: checkpoint.id, code: code), language: language) {
        case .success(let js): user = js
        case .failure(let error): return .compileFailed(error)
        }

        var loaded: (context: JSContext, watchdog: Watchdog)
        do {
            loaded = try testContext(checkpoint, user: user, language: language)
        } catch let failure as LoadFailure {
            return failure.outcome
        } catch {
            return .failed("\(error)")
        }

        let names = loaded.context.evaluateScript("__tests.names()")?.toString()
            .flatMap { try? JSONDecoder().decode([String].self, from: Data($0.utf8)) } ?? []
        let own = checkpoint.pieces
        var results: [TestResult] = []

        for index in names.indices {
            let (context, watchdog) = loaded
            let tests = context.objectForKeyedSubscript("__tests")!
            // A time limit for each half: the reference doesn't eat into the one for the learner's piece.
            watchdog.arm(seconds: Self.testTimeLimit)
            let mine = tests.invokeMethod("runMine", withArguments: [index, context.objectForKeyedSubscript("__user") as Any, own, language.rawValue])
            watchdog.disarm()
            var value: JSValue?
            if !watchdog.fired, context.exception == nil {
                watchdog.arm(seconds: Self.testTimeLimit)
                value = tests.invokeMethod("withReference", withArguments: [mine as Any])
                watchdog.disarm()
            }

            if watchdog.fired {
                results.append(TestResult(index: index, name: names[index], outcome: .timedOut, steps: [], logs: []))
                // The interrupted context may have been left half done: the next test starts in a new one.
                guard let fresh = try? testContext(checkpoint, user: user, language: language) else { break }
                loaded = fresh
                continue
            }
            if let e = context.exception {
                return .failed(language.t(
                    "the test harness failed on \(names[index]): \(e)",
                    "o harness falhou no teste \(names[index]): \(e)"
                ))
            }
            guard let text = value?.toString(), let run = try? JSONDecoder().decode(Run.self, from: Data(text.utf8)) else {
                return .failed(language.t(
                    "the test harness did not return a result for \(names[index])",
                    "o harness não devolveu o teste \(names[index])"
                ))
            }
            results.append(TestResult(index: index, name: run.name, outcome: run.passed ? .passed : .failed, steps: run.steps.map { $0.inWords(of: language) }, logs: run.logs))
        }
        return .ran(results)
    }

    private struct Run: Decodable {
        let name: String
        let passed: Bool
        let steps: [TestStep]
        let logs: [String]
    }
}
