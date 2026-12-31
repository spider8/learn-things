import Foundation
import LearnCore

/// A program (from the Playground, from a chapter example, or from a prediction) after running.
public struct RunOutcome: Sendable {
    /// The compile or syntax errors (and then `process` is nil), or the warnings and complaints of
    /// a program that ran.
    public let diagnostics: [Diagnostic]
    /// Nil when it didn't compile, or when the syntax was refused.
    public let process: ProcessResult?
    /// How long the compiler took; nil in a language that doesn't compile (shell).
    public let compileTime: Duration?
    /// The panic that brought the program down, if that was it.
    public let panic: Panic?
    /// What the app read in a report on standard error that doesn't explain itself: Go's data race.
    public let finding: Finding?

    public init(diagnostics: [Diagnostic], process: ProcessResult?, compileTime: Duration? = nil, panic: Panic? = nil,
                finding: Finding? = nil) {
        self.diagnostics = diagnostics
        self.process = process
        self.compileTime = compileTime
        self.panic = panic
        self.finding = finding
    }

    public struct Finding: Sendable, Hashable {
        public let message: String
        public let location: SourceLocation?

        public init(message: String, location: SourceLocation?) {
            self.message = message
            self.location = location
        }
    }

    public struct Panic: Sendable, Hashable {
        public let message: String
        public let location: SourceLocation?
        /// Go's `fatal error:` instead of `panic:`: a deadlock, which not even `recover` catches.
        public let fatal: Bool

        public init(message: String, location: SourceLocation?, fatal: Bool = false) {
            self.message = message
            self.location = location
            self.fatal = fatal
        }
    }

    /// It compiled (or passed the syntax read) and ran.
    public var ran: Bool { process != nil }
    public var errors: [Diagnostic] { diagnostics.filter { $0.level == .error } }
    public var warnings: [Diagnostic] { diagnostics.filter { $0.level == .warning } }
}

/// The result of a test.
public struct TestResult: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable {
        case passed, failed, timedOut
        /// It went past the output cap and was interrupted: almost always a loop that doesn't end.
        case printedTooMuch
    }

    public let index: Int
    public let test: TestCase
    public let outcome: Outcome
    /// What the test said when it failed, or the panic message.
    public let message: String?
    /// The two sides of a value comparison (`assert_eq!`, `check`): what the learner's code gave
    /// and what was expected.
    public let obtained: String?
    public let expected: String?
    /// In a test with several failed comparisons, each one with its two sides.
    public let comparisons: [ValueComparison]
    /// Where it broke: the panic's line in the learner's file, or the line of the test that complained.
    public let location: SourceLocation?
    /// It was a panic, not a complaint from the test.
    public let panicked: Bool
    /// The panic is a Go `fatal error:`, such as a deadlock.
    public let fatal: Bool
    /// What the code printed during the test.
    public let output: String
    /// In a test that runs the whole program, what didn't match.
    public let mismatches: [Mismatch]
    /// The execution, in a test that runs the whole program.
    public let process: ProcessResult?
    /// The program's complaints that point at one of its lines.
    public let diagnostics: [Diagnostic]
    /// A failure of the app, not of the learner's code.
    public let failure: String?

    public init(index: Int, test: TestCase, outcome: Outcome, message: String? = nil, obtained: String? = nil,
                expected: String? = nil, comparisons: [ValueComparison] = [], location: SourceLocation? = nil,
                panicked: Bool = false, fatal: Bool = false, output: String = "",
                mismatches: [Mismatch] = [], process: ProcessResult? = nil, diagnostics: [Diagnostic] = [], failure: String? = nil) {
        self.index = index
        self.test = test
        self.outcome = outcome
        self.message = message
        self.obtained = obtained
        self.expected = expected
        self.comparisons = !comparisons.isEmpty || (obtained == nil && expected == nil) ? comparisons
            : [ValueComparison(obtained: obtained ?? "", expected: expected ?? "")]
        self.location = location
        self.panicked = panicked
        self.fatal = fatal
        self.output = output
        self.mismatches = mismatches
        self.process = process
        self.diagnostics = diagnostics
        self.failure = failure
    }

    public var passed: Bool { outcome == .passed }
}

/// A value comparison that failed.
public struct ValueComparison: Sendable, Hashable {
    /// What was compared, as the test names it: `Conceito(90)`.
    public let what: String?
    public let obtained: String
    public let expected: String

    public init(_ what: String? = nil, obtained: String, expected: String) {
        self.what = what
        self.obtained = obtained
        self.expected = expected
    }
}

/// What didn't match in a test that runs the whole program.
public enum Mismatch: Sendable, Hashable {
    case stdout(expected: String, got: String)
    case status(expected: ExitRule, got: Int32)
    /// Standard error should contain `expected`.
    case stderr(expected: String, got: String)
    /// The file should have this content.
    case file(name: String, expected: String, got: String)
    /// The file should be in the folder with this content. `existed`: it was there before the
    /// program ran, and the program deleted or renamed it.
    case missing(name: String, expected: String, existed: Bool)
    /// The file shouldn't be in the folder. `existed`: it was there before, and the program should
    /// have deleted it; otherwise, the program created it.
    case leftover(name: String, existed: Bool)
}

public enum SuiteOutcome: Sendable {
    /// The tests ran; `warnings` are the compiler warnings of code that compiled.
    case ran([TestResult], warnings: [Diagnostic])
    /// It didn't compile (or the syntax was refused, or the checker that runs before the tests
    /// complained): no test ran.
    case compileFailed([Diagnostic])
    /// The code uses what the exercise forbids, and didn't even run; or it passed everything
    /// without using what the exercise requires, and then `passed` carries the tests.
    case rejected([Exercise.Violation], passed: [TestResult] = [])
    /// The app couldn't run it (no compiler, disk full): the learner's code is not to blame.
    case failed(String)
}

/// A stage of a pipeline and what comes out of it.
public struct StageResult: Sendable, Hashable, Identifiable {
    public let index: Int
    public let command: String
    public let process: ProcessResult?
    public var id: Int { index }

    public init(index: Int, command: String, process: ProcessResult?) {
        self.index = index
        self.command = command
        self.process = process
    }
}

/// A pipeline at the end of an example, to run stage by stage: what comes before it and each
/// command, as it shows and as it runs.
public struct PipelineTrace: Sendable, Hashable {
    /// What runs before the pipeline (variables, functions, `cd`).
    public let preamble: String
    /// Each stage as it shows on screen, on one line.
    public let stages: [String]
    /// Each stage as it is in the code, with its line breaks.
    public let sources: [String]

    public init(preamble: String, stages: [String], sources: [String]) {
        self.preamble = preamble
        self.stages = stages
        self.sources = sources
    }

    /// The script that runs only up to stage `index`. What the start of the block prints is left
    /// out: with two pipelines in a row, the first one's output showed at the top of each stage of
    /// the second.
    public func script(through index: Int) -> String {
        let pipeline = sources[...index].joined(separator: " | ")
        if preamble.isEmpty { return pipeline + "\n" }
        // After `&&` or `||`, the pipeline depends on the previous command, and nothing goes between the two.
        if preamble.hasSuffix("&&") || preamble.hasSuffix("||") { return preamble + "\n" + pipeline + "\n" }
        // `exec`, not `{ }` or `( )`: the variables, the functions, and the `cd` stay in effect,
        // and the code's lines keep the same numbers.
        return "exec 3>&1 >/dev/null; " + preamble + "\nexec >&3 3>&-; " + pipeline + "\n"
    }
}

public extension Duration {
    /// The whole seconds, for the time limit messages.
    var seconds: Int { Int(components.seconds) }
}
