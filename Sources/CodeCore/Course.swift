import Foundation
import LearnCore

/// A chapter: text to read, with examples that run, and the exercises that practice what it
/// teaches. In a course with guides (the shell one), the course chapters come first and the
/// in-depth guides after.
public struct Chapter: Identifiable, Hashable, Sendable {
    public enum Part: String, Sendable, Hashable, Decodable {
        /// The course, to be read in order.
        case course
        /// An in-depth guide to one tool, for reference.
        case guide
    }

    public let id: String
    public let part: Part
    /// The position inside the part: chapter 3 of the course, guide 2.
    public let number: Int
    public let title: String
    /// The opening, in italics below the title.
    public let summary: String
    /// Markdown: `##`, lists with `- `, `> ` for notes, and code blocks.
    public let text: String
    /// The chapter's example that is also available in the Playground's list.
    public let sample: String?
    public let exercises: [Exercise]

    /// What the lists call a chapter: "3. Structs", and a guide "Guia 2 · Goroutines".
    public static func listName(_ part: Part, number: Int, title: String, language: AppLanguage) -> String {
        switch part {
        case .course: "\(number). \(title)"
        case .guide: language.t("Guide \(number) · ", "Guia \(number) · ") + title
        }
    }
}

/// An exercise: a file for the learner to complete or fix until the tests pass, or, in prediction
/// ones, a finished program they bet on before running.
public struct Exercise: Identifiable, Hashable, Sendable {
    /// The folder name; the same in both languages, because progress and routes use it.
    public let id: String
    public let chapter: String
    /// The language of the course the exercise came from: it picks the names and messages of the tests.
    public let language: AppLanguage
    /// The name of the learner's file, which shows in every error: `oven_time.rs`, `dobro.go`, `conta.sh`.
    public let fileName: String
    public let title: String
    public let concept: String
    public let kind: Kind
    /// The statement in Markdown.
    public let summary: String
    public let hints: [String]
    public let starter: String
    public let solution: String
    /// The test file as the author wrote it (the Rust module, the Go `_test.go`). Empty when the
    /// tests are data (the script ones) and in prediction ones.
    public let testSource: String
    public let tests: [TestCase]
    /// Words the learner's code can't use, such as `clone` in a refactoring exercise.
    public let forbidden: [WordRule]
    /// What the learner's code needs to have, when the tests don't notice its absence: the `set
    /// -euo pipefail` that the statement says to keep.
    public let required: [WordRule]
    /// Only in prediction ones.
    public let prediction: Prediction?
    /// The course's example files that go into each test's folder.
    public let data: [String]
    /// What `exercise.json` carries beyond the common fields, for the language's engine: `race` in
    /// Go, `builtinsOnly` in shell.
    public let options: [String: JSONValue]

    public init(id: String, chapter: String, language: AppLanguage, fileName: String, title: String, concept: String,
                kind: Kind, summary: String, hints: [String], starter: String, solution: String, testSource: String,
                tests: [TestCase], forbidden: [WordRule] = [], required: [WordRule] = [], prediction: Prediction? = nil,
                data: [String] = [], options: [String: JSONValue] = [:]) {
        self.id = id
        self.chapter = chapter
        self.language = language
        self.fileName = fileName
        self.title = title
        self.concept = concept
        self.kind = kind
        self.summary = summary
        self.hints = hints
        self.starter = starter
        self.solution = solution
        self.testSource = testSource
        self.tests = tests
        self.forbidden = forbidden
        self.required = required
        self.prediction = prediction
        self.data = data
        self.options = options
    }

    public enum Kind: String, Sendable, Decodable {
        /// The code doesn't compile, or has a bug; the learner fixes it.
        case fix
        /// The learner writes the body of the functions, or the script.
        case write
        /// The learner reads a program and says what happens when it runs.
        case predict
        /// The code works in a way the exercise forbids (a copy, a loop); the learner rewrites it
        /// without that, and the tests still pass.
        case refactor
    }

    /// A word the learner's code can't have, or needs to have. Comments and quoted text don't count.
    public struct WordRule: Hashable, Sendable, Decodable {
        /// A whole word: `clone` catches `.clone()`, but not `clonar`.
        public let word: String
        /// Why it isn't allowed, or why it is needed, in one sentence.
        public let reason: String
        /// A regular expression searched for instead of `word`, which then is only the name shown
        /// to the learner: "a loop, any loop", "the constant used, and not just declared". A
        /// required word searches the whole code for it; a forbidden one, each line.
        public let pattern: String?

        public init(word: String, reason: String, pattern: String? = nil) {
            self.word = word
            self.reason = reason
            self.pattern = pattern
        }

        func appears(in text: Substring) -> Bool {
            guard let pattern else { return Exercise.containsWord(word, in: text) }
            return text.range(of: pattern, options: .regularExpression) != nil
        }
    }

    /// A forbidden word the learner's code uses, or a required one it doesn't have.
    public struct Violation: Hashable, Sendable {
        public let word: String
        public let reason: String
        /// Where the forbidden word is; `nil` when the violation is a missing required one.
        public let line: Int?
    }

    /// A program, the possible answers, and what it really does.
    public struct Prediction: Hashable, Sendable, Decodable {
        public let options: [Option]
        /// The `id` of the right option.
        public let answer: String
        /// Checked in the package tests against the real tool, so that the answer never lies.
        public let expect: Expectation
        /// Markdown, shown after the answer.
        public let explanation: String

        public struct Option: Hashable, Sendable, Decodable, Identifiable {
            public let id: String
            public let label: String
        }

        /// What the program does: fails to compile with an error that contains `error`, or runs and
        /// prints `output` (with status `status`, and `stderr` on standard error), or panics (with
        /// a message that contains `panic`, if given).
        public struct Expectation: Hashable, Sendable, Decodable {
            public let error: String?
            public let output: String?
            public let panics: Bool?
            public let panic: String?
            public let status: Int32?
            public let stderr: String?

            enum CodingKeys: String, CodingKey { case error, output, stdout, panics, panic, status, stderr }

            public init(from decoder: any Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                error = try c.decodeIfPresent(String.self, forKey: .error)
                // The shell course calls the output `stdout`.
                output = try c.decodeIfPresent(String.self, forKey: .output) ?? c.decodeIfPresent(String.self, forKey: .stdout)
                panics = try c.decodeIfPresent(Bool.self, forKey: .panics)
                panic = try c.decodeIfPresent(String.self, forKey: .panic)
                status = try c.decodeIfPresent(Int32.self, forKey: .status)
                stderr = try c.decodeIfPresent(String.self, forKey: .stderr)
            }
        }

        public var correctOption: Option? { options.first { $0.id == answer } }
    }

    /// The code of a test's function, for the screen to show what it calls.
    public func testCode(of test: TestCase) -> TestCode? {
        guard let function = test.function else { return nil }
        let lines = testSource.components(separatedBy: "\n")
        let opening = try! Regex("^\\s*(?:fn|func)\\s+\(NSRegularExpression.escapedPattern(for: function))\\s*\\(")
        guard var first = lines.firstIndex(where: { $0.firstMatch(of: opening) != nil }) else { return nil }
        // The tests are formatted: the brace that closes the function is at the function's indent.
        let closing = lines[first].prefix(while: \.isWhitespace) + "}"
        guard let last = lines[first...].firstIndex(where: { $0 == closing }) else { return nil }
        // A `#[should_panic]` changes what the test expects.
        while first > 0, lines[first - 1].contains("#[should_panic") { first -= 1 }
        return TestCode(firstLine: first + 1, lines: Array(lines[first...last]))
    }

    /// The forbidden words that show up in the code. `clean` is the code with comments and strings
    /// replaced by spaces, as the language's highlighter sees them.
    public func violations(inCleaned clean: String) -> [Violation] {
        guard !forbidden.isEmpty else { return [] }
        var out: [Violation] = []
        for (n, line) in clean.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            for rule in forbidden where rule.appears(in: line) {
                out.append(Violation(word: rule.word, reason: rule.reason, line: n + 1))
            }
        }
        return out
    }

    /// The required words that don't show up in the code.
    public func missing(inCleaned clean: String) -> [Violation] {
        required
            .filter { !$0.appears(in: clean[...]) }
            .map { Violation(word: $0.word, reason: $0.reason, line: nil) }
    }

    static func containsWord(_ word: String, in line: Substring) -> Bool {
        var rest = line[...]
        while let r = rest.range(of: word) {
            let before = r.lowerBound == line.startIndex ? nil : line[line.index(before: r.lowerBound)]
            let after = r.upperBound == line.endIndex ? nil : line[r.upperBound]
            func isWord(_ c: Character?) -> Bool { c.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false }
            if !isWord(before), !isWord(after) { return true }
            rest = line[r.upperBound...]
        }
        return false
    }
}

/// A test of the exercise. The Rust and Go ones call a function of the test file; the shell ones
/// run the whole script with arguments, input, and files, and compare what comes out.
public struct TestCase: Hashable, Sendable {
    /// "Doubles a positive number".
    public let title: String
    /// The test function: `dobra_positivo`, `TestDobro`.
    public let function: String?
    /// How to run the whole program and what to expect from it.
    public let program: ProgramTest?

    public init(title: String, function: String? = nil, program: ProgramTest? = nil) {
        self.title = title
        self.function = function
        self.program = program
    }
}

/// A function of the test file, with the line number where it starts there.
public struct TestCode: Hashable, Sendable {
    public let firstLine: Int
    public let lines: [String]

    /// The lines numbered like those in errors, with a mark on the one that failed.
    public func numbered(marking failed: Int?) -> String {
        let width = String(firstLine + lines.count - 1).count
        return lines.enumerated().map { i, text in
            let number = String(firstLine + i)
            return (firstLine + i == failed ? "▸ " : "  ") + String(repeating: " ", count: width - number.count)
                + "\(number) │ " + text.replacingOccurrences(of: "\t", with: "    ")
        }.joined(separator: "\n")
    }
}

/// The exit status a test accepts. In `tests.json`: a number, `"nonzero"`, or `"any"`. The number
/// is only used when the statement says it.
public enum ExitRule: Hashable, Sendable, Decodable, ExpressibleByIntegerLiteral {
    case code(Int32)
    /// Any one except 0: the statement only asks the program to report the failure.
    case nonzero
    /// The statement says nothing about the status: finding nothing is 0 in `awk` and 1 in `grep`.
    case any

    public init(integerLiteral value: Int32) { self = .code(value) }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let code = try? c.decode(Int32.self) { self = .code(code); return }
        switch try c.decode(String.self) {
        case "nonzero": self = .nonzero
        case "any": self = .any
        case let other: throw DecodingError.dataCorruptedError(in: c, debugDescription: "status: \(other)")
        }
    }

    public func accepts(_ status: Int32) -> Bool {
        switch self {
        case .code(let code): status == code
        case .nonzero: status != 0
        case .any: true
        }
    }

    /// How the screen writes it after "esperado".
    public func text(in lang: AppLanguage) -> String {
        switch self {
        case .code(let code): String(code)
        case .nonzero: lang.t("anything but 0", "qualquer um diferente de 0")
        case .any: lang.t("any", "qualquer um")
        }
    }
}

/// One run of the learner's program, with arguments, input, and files, and what it must produce.
public struct ProgramTest: Hashable, Sendable, Decodable {
    public let args: [String]
    /// What arrives on standard input; without it, the input is `/dev/null`.
    public let stdin: String?
    /// Files created in the test's folder before running: name → content. In shell, a name ending
    /// in `/` is an empty folder, here and in `filesAfter`.
    public let files: [String: String]
    /// The exact output. One line break more or less at the end doesn't count.
    public let stdout: String?
    /// The expected exit status; without it, 0.
    public let status: ExitRule
    /// A snippet that must show up on standard error.
    public let stderr: String?
    /// Files that must exist afterwards, with this exact content.
    public let filesAfter: [String: String]
    /// Files that must not exist afterwards (a temporary one the script should delete).
    public let absent: [String]

    public init(args: [String] = [], stdin: String? = nil, files: [String: String] = [:], stdout: String? = nil,
                status: ExitRule = 0, stderr: String? = nil, filesAfter: [String: String] = [:], absent: [String] = []) {
        self.args = args
        self.stdin = stdin
        self.files = files
        self.stdout = stdout
        self.status = status
        self.stderr = stderr
        self.filesAfter = filesAfter
        self.absent = absent
    }

    enum CodingKeys: String, CodingKey { case args, stdin, files, stdout, status, stderr, filesAfter, absent }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        args = try c.decodeIfPresent([String].self, forKey: .args) ?? []
        stdin = try c.decodeIfPresent(String.self, forKey: .stdin)
        files = try c.decodeIfPresent([String: String].self, forKey: .files) ?? [:]
        stdout = try c.decodeIfPresent(String.self, forKey: .stdout)
        status = try c.decodeIfPresent(ExitRule.self, forKey: .status) ?? 0
        stderr = try c.decodeIfPresent(String.self, forKey: .stderr)
        filesAfter = try c.decodeIfPresent([String: String].self, forKey: .filesAfter) ?? [:]
        absent = try c.decodeIfPresent([String].self, forKey: .absent) ?? []
    }

    /// The test's command line as one would type it in the terminal: `bash conta.sh "a b" < entrada`.
    public func commandLine(runner: String, file: String) -> String {
        var parts = [runner, file] + args.map(Self.quoted)
        if stdin != nil { parts.append("< stdin") }
        return parts.joined(separator: " ")
    }

    static func quoted(_ arg: String) -> String {
        if !arg.isEmpty, arg.allSatisfy({ $0.isLetter || $0.isNumber || "-_./=:,+%@".contains($0) }) { return arg }
        return "'" + arg.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// An example file of the course: it is in the folder of every example and of the Playground.
public struct DataFile: Hashable, Sendable, Identifiable {
    public let name: String
    public let content: String
    public var id: String { name }

    public var lineCount: Int { content.reduce(0) { $1 == "\n" ? $0 + 1 : $0 } }
}

public struct Course: Sendable {
    public let id: CourseID
    public let language: AppLanguage
    public let chapters: [Chapter]
    public let data: [DataFile]

    public var exercises: [Exercise] { chapters.flatMap(\.exercises) }
    public var lessons: [Chapter] { chapters.filter { $0.part == .course } }
    public var guides: [Chapter] { chapters.filter { $0.part == .guide } }

    public func chapter(id: String) -> Chapter? { chapters.first { $0.id == id } }
    public func exercise(id: String) -> Exercise? { exercises.first { $0.id == id } }

    /// The example files by name, for a run's folder.
    public var dataFiles: [String: String] {
        Dictionary(uniqueKeysWithValues: data.map { ($0.name, $0.content) })
    }

    public func next(after exercise: Exercise) -> Exercise? {
        let all = exercises
        guard let i = all.firstIndex(of: exercise), i + 1 < all.count else { return nil }
        return all[i + 1]
    }

    public func previous(before exercise: Exercise) -> Exercise? {
        let all = exercises
        guard let i = all.firstIndex(of: exercise), i > 0 else { return nil }
        return all[i - 1]
    }

    /// The learner can solve the exercises in any order.
    public func successMessage(after exercise: Exercise, solvedCount: Int) -> String {
        let remaining = exercises.count - solvedCount
        if remaining == 0 {
            return language.t("You have finished every exercise.", "Você terminou todos os exercícios.")
        }
        if let next = next(after: exercise) {
            // A title that already ends in punctuation ("Quem sobrou?") doesn't get another period.
            let title = next.title.last.map { ".?!".contains($0) } == true ? next.title : next.title + "."
            return language.t("Next: ", "Próximo: ") + title
        }
        return remaining == 1
            ? language.t("1 exercise left.", "Falta 1 exercício.")
            : language.t("\(remaining) exercises left.", "Faltam \(remaining) exercícios.")
    }

    /// Reads `<idioma>/chapters/index.json`, one `<id>.md` per chapter, the
    /// `<idioma>/exercises/<id>` folder of each exercise the index cites, and the files in
    /// `<idioma>/data`, if any. The ids are the same in both languages: progress and routes use
    /// them.
    public static func load(_ format: CourseFormat, from resources: URL, language: AppLanguage) throws -> Course {
        let base = resources.appendingPathComponent(language.rawValue)
        let chapters = base.appendingPathComponent("chapters")
        let index = try chapterIndex(in: base)
        let exercises = base.appendingPathComponent("exercises")
        var counters: [Chapter.Part: Int] = [:]
        let loaded = try index.map { entry in
            let part = entry.part ?? .course
            counters[part, default: 0] += 1
            let text = try String(contentsOf: chapters.appendingPathComponent(entry.id + ".md"), encoding: .utf8)
            return Chapter(
                id: entry.id,
                part: part,
                number: counters[part]!,
                title: entry.title,
                summary: entry.summary,
                text: text,
                sample: format.sample(text),
                exercises: try entry.exercises.map { try loadExercise($0, chapter: entry.id, language: language, format: format, from: exercises) }
            )
        }
        let dataDir = base.appendingPathComponent("data")
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: dataDir.path)) ?? [])
            .filter { !$0.hasPrefix(".") }.sorted()
        let data = try names.map { DataFile(name: $0, content: try String(contentsOf: dataDir.appendingPathComponent($0), encoding: .utf8)) }
        return Course(id: format.course, language: language, chapters: loaded, data: data)
    }

    /// The exercise ids in course order, read only from the chapter index: the Welcome screen
    /// counts progress with them without loading the course.
    public static func exerciseIDs(from resources: URL, language: AppLanguage) throws -> [String] {
        try chapterIndex(in: resources.appendingPathComponent(language.rawValue)).flatMap(\.exercises)
    }

    /// An exercise's title, read only from its `exercise.json`.
    public static func exerciseTitle(_ id: String, from resources: URL, language: AppLanguage) throws -> String {
        let meta = resources.appendingPathComponent(language.rawValue).appendingPathComponent("exercises")
            .appendingPathComponent(id).appendingPathComponent("exercise.json")
        return try JSONDecoder().decode(Title.self, from: Data(contentsOf: meta)).title
    }

    /// The exercises in course order, with the title, the chapter, and how they come back in review
    /// (a prediction is answered on the review screen; the rest are redone). Reads the index and
    /// each one's `exercise.json`, without the tests or the files.
    public static func studyItems(from resources: URL, language: AppLanguage) throws -> [StudyItem] {
        let base = resources.appendingPathComponent(language.rawValue)
        let folder = base.appendingPathComponent("exercises")
        return try numberedChapters(in: base, language: language).flatMap { chapter, name in
            try chapter.exercises.map { id in
                let url = folder.appendingPathComponent(id).appendingPathComponent("exercise.json")
                let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: url))
                return StudyItem(id: id, title: meta.title, place: name, review: meta.kind == .predict ? .inline : .redo)
            }
        }
    }

    /// The chapters, with their sections, and the exercises in course order, as screens that open
    /// by route. Reads the index, the chapters' Markdown, and each exercise's `exercise.json`.
    public static func places(from resources: URL, language: AppLanguage) throws -> [CoursePlace] {
        let base = resources.appendingPathComponent(language.rawValue)
        let folder = base.appendingPathComponent("chapters")
        let chapters = try numberedChapters(in: base, language: language).map { chapter, name in
            let markdown = try String(contentsOf: folder.appendingPathComponent(chapter.id + ".md"), encoding: .utf8)
            return CoursePlace(route: "chapter:" + chapter.id, title: name, sections: CourseSection.markdown(markdown))
        }
        let exercises = try studyItems(from: resources, language: language).map {
            CoursePlace(route: "exercise:" + $0.id, title: $0.title, place: $0.place)
        }
        return chapters + exercises
    }

    /// What the global search looks for in the course: each `## ` section of the chapters, which
    /// opens the chapter scrolled to it, and each exercise's statement. Reads the index, the
    /// Markdown, and each exercise's `exercise.json`; solutions, hints, and tests are left out.
    public static func searchDocuments(from resources: URL, language: AppLanguage) throws -> [SearchDocument] {
        let base = resources.appendingPathComponent(language.rawValue)
        let chapters = base.appendingPathComponent("chapters")
        let folder = base.appendingPathComponent("exercises")
        return try chapterIndex(in: base).flatMap { chapter in
            let route = "chapter:" + chapter.id
            let markdown = try String(contentsOf: chapters.appendingPathComponent(chapter.id + ".md"), encoding: .utf8)
            let sections = SearchText.sections(markdown).map { heading, text in
                heading.map {
                    SearchDocument(kind: .section, title: SearchText.plain($0), place: chapter.title, text: text,
                                   target: SearchTarget(route: route, anchor: $0))
                } ?? SearchDocument(kind: .section, title: chapter.title, text: [chapter.summary, text].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                    target: SearchTarget(route: route))
            }
            let exercises = try chapter.exercises.map { id in
                let url = folder.appendingPathComponent(id).appendingPathComponent("exercise.json")
                let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: url))
                return SearchDocument(kind: meta.kind == .predict ? .question : .exercise, title: meta.title, place: chapter.title,
                                      text: SearchText.plain(meta.summary), target: SearchTarget(route: "exercise:" + id))
            }
            return sections + exercises
        }
    }

    private static func chapterIndex(in base: URL) throws -> [ChapterEntry] {
        let url = base.appendingPathComponent("chapters").appendingPathComponent("index.json")
        return try JSONDecoder().decode([ChapterEntry].self, from: Data(contentsOf: url))
    }

    /// The chapters with the name the sidebar shows (`Chapter.listName`).
    private static func numberedChapters(in base: URL, language: AppLanguage) throws -> [(ChapterEntry, String)] {
        var counters: [Chapter.Part: Int] = [:]
        return try chapterIndex(in: base).map { entry in
            let part = entry.part ?? .course
            counters[part, default: 0] += 1
            return (entry, Chapter.listName(part, number: counters[part]!, title: entry.title, language: language))
        }
    }

    static func loadExercise(_ id: String, chapter: String, language: AppLanguage, format: CourseFormat, from folder: URL) throws -> Exercise {
        let dir = folder.appendingPathComponent(id)
        func read(_ name: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }
        let metaData = try Data(contentsOf: dir.appendingPathComponent("exercise.json"))
        let meta = try JSONDecoder().decode(ExerciseMeta.self, from: metaData)
        let extension_ = "." + format.fileExtension
        // A prediction exercise is just the program: no tests or solution.
        let predicts = meta.kind == .predict
        if predicts {
            guard let prediction = meta.prediction, prediction.correctOption != nil else { throw LoadError.badPrediction(id) }
        }
        let testSource = predicts ? "" : try read(format.testsFile)
        let tests = predicts ? [] : try format.parseTests(testSource)
        guard predicts || !tests.isEmpty else { throw LoadError.noTests(id) }
        let base = meta.file ?? id
        var options = (try? JSONDecoder().decode([String: JSONValue].self, from: metaData)) ?? [:]
        for key in ExerciseMeta.CodingKeys.allCases { options.removeValue(forKey: key.rawValue) }
        return Exercise(
            id: id,
            chapter: chapter,
            language: language,
            fileName: base.hasSuffix(extension_) ? base : base + extension_,
            title: meta.title,
            concept: meta.concept,
            kind: meta.kind,
            summary: meta.summary,
            hints: meta.hints,
            starter: try read("starter" + extension_),
            solution: predicts ? "" : try read("solution" + extension_),
            testSource: format.testsAreCode ? testSource : "",
            tests: tests,
            forbidden: meta.forbidden ?? [],
            required: meta.required ?? [],
            prediction: predicts ? meta.prediction : nil,
            data: meta.data ?? [],
            options: options
        )
    }

    public enum LoadError: Error {
        case noTests(String)
        /// A prediction with no options, or with the answer not among them.
        case badPrediction(String)
    }

    private struct ChapterEntry: Decodable {
        let id: String
        let part: Chapter.Part?
        let title: String
        let summary: String
        let exercises: [String]
    }

    private struct Title: Decodable {
        let title: String
    }

    private struct Meta: Decodable {
        let title: String
        let kind: Exercise.Kind
        let summary: String
    }

    private struct ExerciseMeta: Decodable {
        let title: String
        let file: String?
        let concept: String
        let kind: Exercise.Kind
        let summary: String
        let hints: [String]
        let forbidden: [Exercise.WordRule]?
        let required: [Exercise.WordRule]?
        let prediction: Exercise.Prediction?
        let data: [String]?

        enum CodingKeys: String, CodingKey, CaseIterable {
            case title, file, concept, kind, summary, hints, forbidden, required, prediction, data
        }
    }

    /// The backtick-fenced blocks of a Markdown text, in order: what comes after the backticks and
    /// the body.
    public static func fencedBlocks(in markdown: String) -> [(info: String, body: String)] {
        var out: [(info: String, body: String)] = []
        var open: (info: String, lines: [String])?
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var block = open {
                if trimmed.hasPrefix("```") {
                    out.append((block.info, block.lines.joined(separator: "\n")))
                    open = nil
                } else {
                    block.lines.append(line)
                    open = block
                }
            } else if trimmed.hasPrefix("```") {
                open = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            }
        }
        return out
    }
}

/// How a programming course stores its files: the code's extension, each exercise's test file, and
/// how to read it.
public struct CourseFormat: Sendable {
    public let course: CourseID
    /// `rs`, `go`, `sh`: the starter code is `starter.<ext>`, the solution `solution.<ext>`.
    public let fileExtension: String
    /// `tests.rs`, `main_test.go`, `tests.json`.
    public let testsFile: String
    /// The test file is code the engine compiles (not data it reads).
    public let testsAreCode: Bool
    public let parseTests: @Sendable (String) throws -> [TestCase]
    /// A chapter's example that also goes to the Playground's list, ready to run.
    public let sample: @Sendable (_ chapterText: String) -> String?

    public init(course: CourseID, fileExtension: String, testsFile: String, testsAreCode: Bool,
                parseTests: @escaping @Sendable (String) throws -> [TestCase],
                sample: @escaping @Sendable (String) -> String? = { _ in nil }) {
        self.course = course
        self.fileExtension = fileExtension
        self.testsFile = testsFile
        self.testsAreCode = testsAreCode
        self.parseTests = parseTests
        self.sample = sample
    }

    /// `Resources/<curso>`: inside it, one folder per language.
    public var resources: URL { LearnResources.directory(for: course) }
}
