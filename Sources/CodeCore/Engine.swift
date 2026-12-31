import Foundation
import LearnCore

/// A language of a programming course: how its files are stored, how the code is colored and
/// edited, how the chapter examples are built, and how errors are explained. What needs the
/// installed tool (compile, run, test) comes from the `CodeToolchain` that `findToolchain` finds.
public protocol CodeLanguage: Sendable {
    var format: CourseFormat { get }
    var editing: EditingStyle { get }
    /// The languages of chapter blocks that belong to this language, and are colored as it: `rust`;
    /// `bash` and `sh`.
    var codeTags: Set<String> { get }
    /// The file a chapter example runs in, whose name shows in the messages.
    var exampleFile: String { get }
    func highlight(_ code: String) -> [HighlightSpan]
    /// A chapter code block: `info` is what comes after the backticks.
    func example(info: String, body: String) -> CodeExample
    /// The name of each exercise kind, as it shows in the sidebar and in the statement.
    func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String
    /// A message's short title: `erro[E0382]`, `go vet · main.go:4`, `ShellCheck`.
    func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String
    /// The short explanation of a compiler message, if it is one of the known ones.
    func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry?
    /// The short explanation of a known panic.
    func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry?
    /// The explanations of the known complaints in a whole standard error output.
    func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry]
    /// A link to the explanation of a warning in the tool's documentation (the ShellCheck wiki).
    func documentation(for diagnostic: Diagnostic) -> URL?
    /// The file that holds an exercise's tests, as it shows in failure messages.
    func testFile(for exercise: Exercise) -> String?
    /// Looks for the installed tool. An app opened from Finder doesn't inherit the terminal's PATH,
    /// so each language knows where to look.
    func findToolchain() async -> ToolchainSearch
}

public extension CodeLanguage {
    var course: CourseID { format.course }

    func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry? { nil }
    func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry] { [] }
    func documentation(for diagnostic: Diagnostic) -> URL? { nil }
    func testFile(for exercise: Exercise) -> String? { nil }

    func loadCourse(_ language: AppLanguage, from resources: URL? = nil) throws -> Course {
        try Course.load(format, from: resources ?? format.resources, language: language)
    }

    /// A chapter's code blocks, in order.
    func examples(in markdown: String) -> [CodeExample] {
        Course.fencedBlocks(in: markdown).map { example(info: $0.info, body: $0.body) }
    }

    /// The code with comments and quoted text replaced by spaces, keeping the line breaks in place:
    /// what is left is what counts for a forbidden word.
    func withoutCommentsAndStrings(_ code: String) -> String {
        var units = Array(code.utf16)
        for span in highlight(code) where span.kind == .comment || span.kind == .string {
            for i in span.range.location..<min(units.count, NSMaxRange(span.range)) where units[i] != 0x0A {
                units[i] = 0x20
            }
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// The forbidden words the code uses, outside comments and strings.
    func violations(of exercise: Exercise, in code: String) -> [Exercise.Violation] {
        exercise.forbidden.isEmpty ? [] : exercise.violations(inCleaned: withoutCommentsAndStrings(code))
    }

    /// A run in which everything passed is still refused when a required word is missing. This
    /// comes after the tests so that the learner first sees the compiler error or the failing test.
    func requiring(_ exercise: Exercise, in code: String, _ outcome: SuiteOutcome) -> SuiteOutcome {
        guard !exercise.required.isEmpty, case .ran(let results, _) = outcome, results.allSatisfy(\.passed) else { return outcome }
        let missing = exercise.missing(inCleaned: withoutCommentsAndStrings(code))
        return missing.isEmpty ? outcome : .rejected(missing, passed: results)
    }
}

/// The result of searching for the language's tool.
public enum ToolchainSearch: Sendable {
    case found(any CodeToolchain)
    /// Found none, or found one too old for the course.
    case missing(outdated: (any CodeToolchain)?)
}

/// The installed tool (`rustc`, `go`, `bash`), ready to create whoever runs the code.
public protocol CodeToolchain: Sendable {
    /// The full version, as the tool reports it: "rustc 1.100.1 (20ddd0171 2026-11-25)".
    var version: String { get }
    /// The short line at the top of the sidebar: "rustc 1.100.1 · 2024 edition", "Go 1.25.4".
    func summary(in language: AppLanguage) -> String
    /// The name and short version, on the Welcome screen: "rustc 1.100.1", "Go 1.25.4", "bash 3.2.57".
    var title: String { get }
    /// The path of the main tool.
    var location: String { get }
    /// One line about how the app uses it: "2024 edition, in debug mode."
    func note(in language: AppLanguage) -> String
    func runner(language: AppLanguage) -> any CodeRunner
}

/// A program to run: the code, the file name (which shows in messages), and whatever else the
/// language accepts.
public struct Program: Sendable {
    public let code: String
    public let fileName: String
    public let stdin: String?
    public let arguments: [String]
    /// Files created in the run's folder.
    public let files: [String: String]
    /// Also runs the checker (ShellCheck), whose complaints come back as warnings.
    public let lint: Bool

    public init(code: String, fileName: String, stdin: String? = nil, arguments: [String] = [], files: [String: String] = [:],
                lint: Bool = false) {
        self.code = code
        self.fileName = fileName
        self.stdin = stdin
        self.arguments = arguments
        self.files = files
        self.lint = lint
    }
}

/// Whoever compiles, runs, and tests the learner's code. Each run uses its own temporary folder,
/// deleted at the end.
public protocol CodeRunner: Sendable {
    /// Time limit for each test and each program: an endless loop is interrupted here.
    var testTimeLimit: Duration { get }
    var runTimeLimit: Duration { get }
    /// Runs the exercise's tests with the learner's code.
    func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome
    func run(_ program: Program) async -> RunOutcome
    /// A chapter example, with the messages seen as they are in the block.
    func run(example: CodeExample, course: Course) async -> RunOutcome
    /// The program of a prediction exercise, really run after the answer.
    func reveal(_ exercise: Exercise, course: Course) async -> RunOutcome
    /// Each prefix of a pipeline: only the first stage, the first two, and so on.
    func stages(_ trace: PipelineTrace, course: Course) async -> [StageResult]
}

public extension CodeRunner {
    func stages(_ trace: PipelineTrace, course: Course) async -> [StageResult] { [] }
}
