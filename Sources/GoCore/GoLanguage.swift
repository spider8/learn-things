import CodeCore
import Foundation
import LearnCore

/// The Go course for the common engine: `.go` files, tests in a `main_test.go`, highlighting, the
/// glossary of errors and panics, and chapter examples without `package` or `import`.
public struct GoLanguage: CodeLanguage {
    public init() {}

    public var format: CourseFormat {
        CourseFormat(course: .go, fileExtension: "go", testsFile: "main_test.go", testsAreCode: true, parseTests: Self.parseTests)
    }

    public var editing: EditingStyle {
        EditingStyle(indent: "\t", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true, indentsByLevel: true)
    }

    public var codeTags: Set<String> { ["go"] }

    public var exampleFile: String { "main.go" }

    public func highlight(_ code: String) -> [HighlightSpan] { Highlighter.go(code) }

    public func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String {
        switch kind {
        case .fix: language.t("Make it compile", "Faça compilar")
        case .write: language.t("Implement", "Implemente")
        case .predict: language.t("Predict", "Preveja")
        case .refactor: language.t("Refactor", "Refatore")
        }
    }

    /// The compiler error carries the place (`double.go:6`); `go vet`'s, its name.
    public func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String {
        let place = diagnostic.line.map { "\(diagnostic.file ?? ""):\($0)" }
        switch (diagnostic.level, diagnostic.source) {
        case (.error, .checker): return "go vet" + (place.map { " · \($0)" } ?? "")
        case (.error, _): return place ?? language.t("error", "erro")
        default: return language.t("go vet warning", "aviso do go vet") + (diagnostic.line.map { language.t(" · line \($0)", " · linha \($0)") } ?? "")
        }
    }

    public func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry? {
        if diagnostic.readsWhile { return ErrorGlossary.entry(id: "sem-while", in: language) }
        return glossary(forPanic: diagnostic.message, in: language)
    }

    public func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry? {
        ErrorGlossary.match(message, in: language)
    }

    /// Panics have their own explanation; in the raw error output, only the `-race` report.
    public func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry] {
        stderr.contains("WARNING: DATA RACE") ? [ErrorGlossary.entry(id: "corrida", in: language)].compactMap(\.self) : []
    }

    public func testFile(for exercise: Exercise) -> String? { Self.testFileName(exercise) }

    /// `dobro_test.go`: the name Go shows when a test complains.
    public static func testFileName(_ exercise: Exercise) -> String {
        String(exercise.fileName.dropLast(3)) + "_test.go"
    }

    /// A go older than what the app's `go.mod` accepts counts as missing.
    public func findToolchain() async -> ToolchainSearch {
        guard let found = await GoToolchain.locate() else { return .missing(outdated: nil) }
        return found.isSupported ? .found(found) : .missing(outdated: found)
    }

    // MARK: Tests

    /// The file's `func TestX(t *testing.T)`, in order, with the comment right above as the title.
    public static func parseTests(_ tests: String) -> [TestCase] {
        var out: [TestCase] = []
        var doc: [String] = []
        for raw in tests.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("//") {
                doc.append(line.dropFirst(2).trimmingCharacters(in: .whitespaces))
            } else if let match = line.firstMatch(of: /^func\s+(Test[A-Za-z0-9_]*)\s*\(\s*\w+\s+\*testing\.T\s*\)/) {
                let name = String(match.output.1)
                let title = doc.isEmpty ? String(name.dropFirst(4)) : doc.joined(separator: " ")
                out.append(TestCase(title: title, function: name))
                doc = []
            } else {
                doc = []
            }
        }
        return out
    }

    // MARK: Examples

    /// A program that starts with this line runs with the race detector, like Rust's `// rustc
    /// --test`: it's the way to turn on `-race` in the Playground.
    static let raceMarker = "// go run -race"

    static func usesRaceDetector(_ code: String) -> Bool {
        code.prefix { !$0.isNewline }.trimmingCharacters(in: .whitespaces) == raceMarker
    }

    /// A chapter code block. `go` runs, `go,compile_fail` (or `go,erro:<trecho>`) shows the error,
    /// `go,should_panic` expects a panic, `go,aviso` a `go vet` warning, `go,corrida` runs with
    /// `-race` and expects a data race, and `go,ignore` and the other languages are only shown.
    /// Lines with `# ` in front run, but aren't shown.
    ///
    /// An example needs neither `package` nor `import`: the app adds `package main` and the
    /// standard library packages the code uses, on the same first line, so the errors' line numbers
    /// match the block's. Without `func main`, the statements go inside one.
    public func example(info: String, body: String) -> CodeExample {
        let tags = CodeExample.tags(info)
        let lower = tags.map { $0.lowercased() }
        let language = lower.first ?? ""
        let expectedError = tags.first { $0.lowercased().hasPrefix("erro:") }.map { String($0.dropFirst(5)) }
        guard language == "go" else { return .displayOnly(info: info, language: language, body: body) }
        let mode: CodeExample.Mode = if lower.contains("ignore") || lower.contains("no_run") {
            .display
        } else if lower.contains("compile_fail") || expectedError != nil {
            .compileFail
        } else {
            .run
        }
        let lines = body.components(separatedBy: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        let assembled = Self.assemble(code)
        let shown = CodeExample.visibleLines(lines, hidden: Self.isHidden)
        let race = lower.contains("corrida")
        return CodeExample(
            mode: mode,
            info: info,
            language: language,
            display: lines.filter { !Self.isHidden($0) }.joined(separator: "\n"),
            source: assembled.source,
            editable: (race ? Self.raceMarker + "\n\n" : "") + assembled.editable,
            panics: lower.contains("should_panic"),
            warns: lower.contains("aviso"),
            fails: race,
            expectedError: expectedError,
            header: assembled.header,
            shownLine: assembled.origin.map { $0.flatMap { shown[$0] } }
        )
    }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        return trimmed == "#" || trimmed.hasPrefix("# ")
    }

    /// The packages an example can use without `import`, by the name they appear with in the code.
    static let knownPackages: [String: String] = [
        "fmt": "fmt", "strings": "strings", "strconv": "strconv", "errors": "errors", "time": "time",
        "sync": "sync", "os": "os", "sort": "sort", "slices": "slices", "maps": "maps", "math": "math",
        "unicode": "unicode", "utf8": "unicode/utf8", "unsafe": "unsafe", "rand": "math/rand/v2",
        "bytes": "bytes", "bufio": "bufio", "io": "io", "atomic": "sync/atomic", "context": "context",
        "reflect": "reflect", "cmp": "cmp", "iter": "iter", "json": "encoding/json",
    ]

    /// A complete `package main` file from a block's code.
    public static func program(_ code: String) -> String { assemble(code).source }

    typealias Assembled = (source: String, header: String, editable: String, origin: [Int?])

    /// A block's program in two forms. `source` goes to the compiler: the header (`header`) stays
    /// on the same first line, so the errors' line numbers match the block's. `editable` is the
    /// same program written as a person would write it, for the Playground.
    ///
    /// Without `func main`, the loose statements go inside one, at the place where they are.
    /// Functions and types declared among them can't stay inside `main` (a method, for example,
    /// only exists at package level): they go after it, and only those lines change number.
    /// `origin` says, for each line of `source`, which line of `code` it came from.
    static func assemble(_ code: String) -> Assembled {
        let code = code.trimmingSuffixNewline
        let blanked = GoLanguage().withoutCommentsAndStrings(code)
        let lines = code.components(separatedBy: "\n")
        let same: [Int?] = Array(lines.indices)
        if blanked.range(of: #"(?m)^package\s"#, options: .regularExpression) != nil {
            return (code + "\n", "", code + "\n", same)
        }
        let imports = knownPackages.keys.filter { name in
            blanked.range(of: #"(?<![\w.])\#(name)\."#, options: .regularExpression) != nil
        }.map { knownPackages[$0]! }.sorted()
        var header = "package main; "
        if !imports.isEmpty { header += "import (" + imports.map { "\"\($0)\"" }.joined(separator: "; ") + "); " }
        var editableHeader = "package main\n\n"
        switch imports.count {
        case 0: break
        case 1: editableHeader += "import \"\(imports[0])\"\n\n"
        default: editableHeader += "import (\n" + imports.map { "\t\"\($0)\"\n" }.joined() + ")\n\n"
        }

        let plain = blanked.components(separatedBy: "\n")
        if plain.contains(where: { $0.range(of: #"^func\s+main\s*\("#, options: .regularExpression) != nil }) {
            return (header + code + "\n", header, editableHeader + code + "\n", same)
        }
        // Marks the lines that belong to a function, type or constant declaration. Constants leave
        // main along with the functions, which may use them (an enum with `String`).
        var declaration = [Bool](repeating: false, count: lines.count)
        var depth = 0
        for (i, line) in plain.enumerated() {
            let opens = depth > 0 || line.range(of: #"^(func|type|const)\s"#, options: .regularExpression) != nil
            guard opens else { continue }
            declaration[i] = true
            for c in line {
                if c == "{" || c == "(" { depth += 1 }
                if c == "}" || c == ")" { depth -= 1 }
            }
            depth = max(depth, 0)
        }
        let onlyDeclarations = plain.indices.allSatisfy {
            declaration[$0] || plain[$0].allSatisfy(\.isWhitespace)
                || plain[$0].range(of: #"^(var|const)\b|^\s|^[)}]"#, options: .regularExpression) != nil
        }
        if onlyDeclarations {
            // Only declarations: compile and run an empty main.
            return (header + code + "\nfunc main() {}\n", header, editableHeader + code + "\n\nfunc main() {}\n", same + [nil])
        }
        let body = lines.indices.map { declaration[$0] ? "" : lines[$0] }.joined(separator: "\n")
        let moved = lines.indices.filter { declaration[$0] }.map { lines[$0] }.joined(separator: "\n")
        header += "func main() { "
        let source = header + body + "\n}\n" + (moved.isEmpty ? "" : moved + "\n")
        let origin = same + [nil] + lines.indices.filter { declaration[$0] }

        // In the Playground: declarations first, separated by a blank line, and main indented.
        var groups: [String] = []
        for i in lines.indices where declaration[i] {
            if i > 0, declaration[i - 1], !groups.isEmpty { groups[groups.count - 1] += "\n" + lines[i] } else { groups.append(lines[i]) }
        }
        let mainLines = lines.indices.filter { !declaration[$0] }.map { lines[$0] }
            .drop { $0.allSatisfy(\.isWhitespace) }
            .map { $0.isEmpty ? $0 : "\t" + $0 }
        let main = "func main() {\n" + mainLines.joined(separator: "\n").trimmingSuffixNewline + "\n}"
        return (source, header, editableHeader + (groups + [main]).joined(separator: "\n\n") + "\n", origin)
    }

}

extension CodeExample {
    /// An example's errors and panic as seen in the block: without the header the app put on the
    /// first line, and with the snippet pointed at taken from the code that is shown.
    func localize(_ outcome: RunOutcome) -> RunOutcome {
        guard !shownLine.isEmpty else { return outcome }
        let width = header.utf8.count
        // The block's line, and the column without the header, of a `main.go` line:column.
        func shown(_ line: Int, _ column: Int?) -> (line: Int, column: Int?)? {
            guard line >= 1, line <= shownLine.count, let shown = shownLine[line - 1] else { return nil }
            return (shown + 1, line == 1 ? column.map { max($0 - width, 1) } : column)
        }
        // A message can cite another line: `./main.go:14:3: inner declaration of var total int`.
        func renumbered(_ message: String) -> String {
            message.replacing(/(?:\.\/)?main\.go:(\d+)(?::(\d+))?/) { match in
                guard let place = Int(match.output.1).flatMap({ shown($0, match.output.2.flatMap { Int($0) }) }) else { return "main.go" }
                return "main.go:\(place.line)" + (place.column.map { ":\($0)" } ?? "")
            }
        }
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            let d = Diagnostic(id: d.id, level: d.level, source: d.source, message: renumbered(d.message), file: d.file, line: d.line,
                               column: d.column, code: d.code, lint: d.lint, explanation: d.explanation, rendered: d.rendered)
            guard let line = d.line, d.file == "main.go", let place = shown(line, d.column) else { return d }
            return d.moved(line: place.line, column: place.column,
                           rendered: Diagnostic.snippet(display, line: place.line, column: place.column, counting: .bytes))
        }
        var panic = outcome.panic
        if let p = panic, let location = p.location, location.file == "main.go",
           let place = shown(location.line, location.column) {
            panic = RunOutcome.Panic(message: p.message,
                                     location: SourceLocation(file: location.file, line: place.line, column: place.column),
                                     fatal: p.fatal)
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process, compileTime: outcome.compileTime,
                          panic: panic, finding: outcome.finding)
    }

}

private extension String {
    var trimmingSuffixNewline: String { hasSuffix("\n") ? String(dropLast()) : self }
}
