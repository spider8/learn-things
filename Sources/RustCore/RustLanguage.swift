import CodeCore
import Foundation
import LearnCore

/// The Rust course for the common engine: `.rs` files, tests in a `tests.rs` module, highlighting
/// and the rustc error glossary.
public struct RustLanguage: CodeLanguage {
    public init() {}

    public var format: CourseFormat {
        CourseFormat(course: .rust, fileExtension: "rs", testsFile: "tests.rs", testsAreCode: true,
                     parseTests: Self.parseTests,
                     sample: { text in RustLanguage().examples(in: text).first { $0.info == "rust,playground" }?.editable })
    }

    public var editing: EditingStyle {
        EditingStyle(indent: "    ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true, indentsByLevel: true)
    }

    public var codeTags: Set<String> { ["rust"] }

    public var exampleFile: String { "main.rs" }

    public func highlight(_ code: String) -> [HighlightSpan] { Highlighter.rust(code) }

    public func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String {
        switch kind {
        case .fix: language.t("Make it compile", "Faça compilar")
        case .write: language.t("Implement", "Implemente")
        case .predict: language.t("Predict", "Preveja")
        case .refactor: language.t("Refactor", "Refatore")
        }
    }

    public func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String {
        switch diagnostic.level {
        // In English, the same words rustc writes in the terminal.
        case .error: diagnostic.code.map { language.t("error[\($0)]", "erro[\($0)]") } ?? language.t("error", "erro")
        case .warning: language.t("warning", "aviso")
        case .note: language.t("note", "nota")
        case .help: language.t("help", "ajuda")
        case .other: "rustc"
        }
    }

    public func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry? {
        if let entry = ErrorGlossary.entry(diagnostic.code, in: language) { return entry }
        guard diagnostic.level == .error, diagnostic.code == nil else { return nil }
        return ErrorGlossary.entry(forSyntax: diagnostic.message, in: language)
    }

    public func findToolchain() async -> ToolchainSearch {
        if let found = await RustToolchain.locate() { .found(found) } else { .missing(outdated: nil) }
    }

    // MARK: Tests

    /// The `#[test]`s of a test module, with the `///` comment just above as title.
    public static func parseTests(_ tests: String) -> [TestCase] {
        var out: [TestCase] = []
        var doc: [String] = []
        var sawTestAttribute = false
        for raw in tests.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("///") {
                doc.append(line.dropFirst(3).trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("#[test]") {
                sawTestAttribute = true
            } else if line.hasPrefix("#[") {
                continue
            } else if sawTestAttribute, let match = line.firstMatch(of: /^fn\s+([A-Za-z_][A-Za-z0-9_]*)/) {
                let name = String(match.output.1)
                let title = doc.isEmpty ? name.replacingOccurrences(of: "_", with: " ") : doc.joined(separator: " ")
                out.append(TestCase(title: title, function: name))
                doc = []
                sawTestAttribute = false
            } else if !line.isEmpty {
                doc = []
                sawTestAttribute = false
            }
        }
        return out
    }

    /// The test module, in the `tests.rs` file.
    static let testModule = "tests"

    public func testFile(for exercise: Exercise) -> String? { Self.testModule + ".rs" }

    // MARK: Examples

    /// A program that starts with `// rustc --test` is a test suite, compiled with `rustc --test`,
    /// not a program with `fn main`.
    public static func usesTestHarness(_ code: String) -> Bool {
        code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).first == "// rustc --test"
    }

    /// A chapter code block, as in the Rust book: `rust` runs, `compile_fail` (or an error code
    /// like `E0382`) shows the error, `should_panic` expects a panic, `ignore` and other languages
    /// are only shown. Lines starting with `# ` compile but aren't shown; without `fn main`, the
    /// block becomes the body of one.
    public func example(info: String, body: String) -> CodeExample {
        let tags = CodeExample.tags(info).map { $0.lowercased() }
        let language = tags.first ?? ""
        let isRust = language == "rust" || language.isEmpty && tags.contains("compile_fail")
        guard isRust else { return .displayOnly(info: info, language: language, body: body) }
        let mode: CodeExample.Mode = if tags.contains("ignore") || tags.contains("no_run") {
            .display
        } else if tags.contains("compile_fail") || tags.contains(where: { $0.hasPrefix("e0") }) {
            .compileFail
        } else {
            .run
        }
        let lines = body.components(separatedBy: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        let complete = Self.usesTestHarness(code) || code.contains("fn main")
        // The `fn main() {` goes on a line of its own, not on the same one as the code as in Go:
        // rustc shows the whole line in the error's drawing, and the header would show up there.
        let shown = CodeExample.visibleLines(lines, hidden: Self.isHidden)
        return CodeExample(
            mode: mode,
            info: info,
            language: language,
            display: lines.filter { !Self.isHidden($0) }.joined(separator: "\n"),
            source: complete ? code + "\n" : "fn main() {\n" + code + "\n}\n",
            editable: complete ? nil : "fn main() {\n" + indented(code) + "\n}\n",
            panics: tags.contains("should_panic"),
            warns: tags.contains("aviso"),
            expectedError: tags.first { $0.hasPrefix("e0") }?.uppercased(),
            shownLine: complete ? shown : [nil] + shown + [nil]
        )
    }

    /// An example's body indented as inside a `fn main`. The continuation of a multi-line quoted
    /// text stays where it is: the spaces would end up in the text.
    private func indented(_ code: String) -> String {
        let texts = highlight(code).filter { $0.kind == .string }.map(\.range)
        var start = 0
        return code.components(separatedBy: "\n").map { line in
            defer { start += line.utf16.count + 1 }
            let insideText = texts.contains { $0.location < start && start < NSMaxRange($0) }
            return line.isEmpty || insideText ? line : editing.indent + line
        }.joined(separator: "\n")
    }

    /// An example's errors and panic seen as they are in the block: the line counts only the lines
    /// shown, without the `fn main() {` the app put on top and without the hidden ones. In rustc's
    /// drawing the `main.rs` numbers change; those of other files stay.
    static func localize(_ outcome: RunOutcome, of example: CodeExample) -> RunOutcome {
        let shownLine = example.shownLine
        guard !shownLine.isEmpty else { return outcome }
        let file = "main.rs"
        func shown(_ line: Int) -> Int? {
            guard line >= 1, line <= shownLine.count else { return nil }
            return shownLine[line - 1].map { $0 + 1 }
        }
        // An error on a line the block doesn't show is left without a line: its number would point
        // to another one, among those shown.
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            guard d.file == file, let line = d.line else { return d }
            let place = shown(line)
            return d.moved(line: place, column: place == nil ? nil : d.column, rendered: renumber(d.rendered, in: file, with: shown))
        }
        var panic = outcome.panic
        if let p = panic, let location = p.location, location.file == file, let place = shown(location.line) {
            panic = RunOutcome.Panic(message: p.message,
                                     location: SourceLocation(file: file, line: place, column: location.column),
                                     fatal: p.fatal)
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process, compileTime: outcome.compileTime, panic: panic)
    }

    /// Replaces `file`'s line numbers in rustc's text: the `--> main.rs:3:5` and the margin (`3
    /// |`). A line the block doesn't show gets no number. The new number is never larger than the
    /// old one, and takes the same width, so the margin stays aligned.
    static func renumber(_ rendered: String, in file: String, with shown: (Int) -> Int?) -> String {
        var inFile = false
        return rendered.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            if let match = line.firstMatch(of: /^(\s*(?:-->|:::) )(.+?):(\d+):(\d+)$/) {
                inFile = match.output.2 == file
                guard inFile else { return String(line) }
                guard let place = Int(match.output.3).flatMap(shown) else { return "\(match.output.1)\(file)" }
                return "\(match.output.1)\(file):\(place):\(match.output.4)"
            }
            guard inFile, let match = line.firstMatch(of: /^(\s*)(\d+)( [|+~-].*)$/) else { return String(line) }
            let width = match.output.1.count + match.output.2.count
            let number = Int(match.output.2).flatMap(shown).map(String.init) ?? ""
            return String(repeating: " ", count: width - number.count) + number + match.output.3
        }.joined(separator: "\n")
    }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " }
        return trimmed == "#" || trimmed.hasPrefix("# ")
    }
}
