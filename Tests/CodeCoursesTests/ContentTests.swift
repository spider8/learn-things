import Foundation
import Testing
import CodeCore
import LearnCore
import ShellCore

/// The content of each course, in both languages, loads and has what the app needs to show it.
@Suite struct Content {
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func loads(_ course: CodeCourse, _ language: AppLanguage) {
        #expect(course[language].language == language)
        #expect(!course[language].chapters.isEmpty)
        #expect(!course[language].exercises.isEmpty)
    }

    /// The catalog that the journal pages read without opening the course has the same exercises,
    /// in the same order, and only predictions are answered on the review screen.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func studyItemsMatchTheCourse(_ course: CodeCourse, _ language: AppLanguage) throws {
        let items = try Course.studyItems(from: course.engine.format.resources, language: language)
        let exercises = course[language].exercises
        #expect(items.map(\.id) == exercises.map(\.id))
        #expect(items.map(\.title) == exercises.map(\.title))
        for (item, exercise) in zip(items, exercises) {
            #expect((item.review == .inline) == (exercise.kind == .predict), "\(exercise.tag)")
            let chapter = try #require(course[language].chapters.first { $0.id == exercise.chapter })
            #expect(item.place == Chapter.listName(chapter.part, number: chapter.number, title: chapter.title, language: language))
        }
    }

    @Test(arguments: CodeCourse.all)
    func everyExerciseHasWhatItNeeds(_ course: CodeCourse) throws {
        for exercise in course.graded {
            #expect(!exercise.tests.isEmpty, "\(exercise.tag) has no tests")
            #expect(!exercise.hints.isEmpty, "\(exercise.tag) has no hints")
            #expect(exercise.tests.allSatisfy { !$0.title.isEmpty }, "\(exercise.tag): test with no name")
        }
        for exercise in course.exercises {
            if !course.starterPrefixes.isEmpty {
                #expect(course.starterPrefixes.contains { exercise.starter.hasPrefix($0) },
                        "\(exercise.tag): o arquivo começa por \(course.starterPrefixes)")
            }
            let data = course[exercise.language].dataFiles
            for name in exercise.data {
                #expect(data[name] != nil, "\(exercise.tag): the data file \(name) does not exist")
            }
        }
        for exercise in course.predictions {
            let prediction = try #require(exercise.prediction)
            #expect(prediction.options.count >= 3, "\(exercise.tag): too few options")
            #expect(Set(prediction.options.map(\.id)).count == prediction.options.count, "\(exercise.tag): repeated options")
            let expect = prediction.expect
            #expect([expect.error != nil, expect.output != nil, expect.panics == true].filter { $0 }.count == 1,
                    "\(exercise.tag): a expectativa diz uma coisa só")
        }
    }

    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func exerciseIdsAndFilesAreUnique(_ course: CodeCourse, _ language: AppLanguage) {
        let ids = course[language].exercises.map(\.id)
        #expect(Set(ids).count == ids.count)
        let files = course[language].exercises.map(\.fileName)
        #expect(Set(files).count == files.count, "two exercises with the same file")
        #expect(files.allSatisfy { $0.hasSuffix("." + course.engine.format.fileExtension) })
    }

    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func finishingOutOfOrder(_ course: CodeCourse, _ language: AppLanguage) throws {
        let course = course[language]
        let first = try #require(course.exercises.first)
        let last = try #require(course.exercises.last)
        let count = course.exercises.count
        #expect(course.successMessage(after: last, solvedCount: 1) ==
                language.t("\(count - 1) exercises left.", "Faltam \(count - 1) exercícios."))
        #expect(course.successMessage(after: last, solvedCount: count - 1) ==
                language.t("1 exercise left.", "Falta 1 exercício."))
        let next = try #require(course.next(after: first))
        #expect(course.successMessage(after: first, solvedCount: 1).contains(next.title))
        for exercise in [first, last] {
            #expect(course.successMessage(after: exercise, solvedCount: count) ==
                    language.t("You have finished every exercise.", "Você terminou todos os exercícios."))
        }
    }

    /// The chapter reader only understands `## ` headings: a `###` or `#` would show up as text.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func headingsAreSecondLevel(_ course: CodeCourse, _ language: AppLanguage) {
        for chapter in course[language].chapters {
            var inCode = false
            for line in chapter.text.split(separator: "\n", omittingEmptySubsequences: false) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("```") { inCode.toggle(); continue }
                if !inCode, trimmed.hasPrefix("#") {
                    #expect(trimmed.hasPrefix("## "), "\(chapter.id): \(trimmed)")
                }
            }
        }
    }

    /// Every memory diagram in the chapters parses without errors.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func everyMemoryDiagramParses(_ course: CodeCourse, _ language: AppLanguage) {
        var parsed = 0
        for chapter in course[language].chapters {
            for example in course.engine.examples(in: chapter.text) where example.language == "memoria" {
                #expect(throws: Never.self, "\(chapter.id)") { try MemoryDiagram(example.display) }
                // Up to here the block fits next to the stack in the default window; past that, the
                // reader has to scroll the drawing sideways.
                for step in (try? MemoryDiagram(example.display))?.steps ?? [] {
                    for block in step.heap {
                        #expect(block.cells.count <= 18, "\(chapter.id): block \(block.id) has \(block.cells.count) cells")
                    }
                }
                parsed += 1
            }
        }
        #expect((parsed > 0) == course.hasMemoryDiagrams)
    }

    /// The chapters' cheat sheets, folder trees and structs parse without errors, and have the same
    /// shape in both languages.
    @Test(arguments: CodeCourse.all)
    func drawingsParseAndMatch(_ course: CodeCourse) throws {
        func shapes(_ chapter: Chapter) throws -> [String] {
            try course.engine.examples(in: chapter.text).compactMap { example in
                switch example.language {
                case "cola":
                    let rows = try CheatSheet(example.display).rows
                    #expect(rows.allSatisfy { $0.explanation != nil }, "\(chapter.id): command stuck to the explanation")
                    return "cola \(rows.map(\.commands.count))"
                case "pastas":
                    return "pastas \(try FolderTree(example.display).entries.map { "\($0.depth) \($0.isFolder) \($0.note != nil)" })"
                case "alinhamento":
                    return "alinhamento \(try StructLayout.parse(example.display).map { $0.fields.map { "\($0.type) \($0.offset)" } })"
                default: return nil
                }
            }
        }
        for (pt, en) in zip(course.pt.chapters, course.en.chapters) {
            #expect(try shapes(pt) == shapes(en), "\(pt.id)")
        }
    }

    /// A `text` block is terminal output: the cheat sheet and the tree have their own blocks.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func noFenceIsATypedDiagram(_ course: CodeCourse, _ language: AppLanguage) {
        for chapter in course[language].chapters {
            #expect(chapter.text.firstMatch(of: /## (Cola|Cheat sheet)\n+```(?!cola\n)/) == nil, "\(chapter.id): cola em texto")
            for example in course.engine.examples(in: chapter.text) where example.mode == .display {
                #expect(example.display.firstMatch(of: /[\u{2500}-\u{257F}]/) == nil, "\(chapter.id): drawing strokes")
            }
        }
    }
}

/// A required word is only enforced after the tests pass, and doesn't count inside a comment.
@Test func requiredWordsAreCheckedAfterTheTests() {
    let test = TestCase(title: "a")
    let exercise = Exercise(id: "x", chapter: "c", language: .en, fileName: "x.sh", title: "", concept: "", kind: .fix, summary: "",
                            hints: [], starter: "", solution: "", testSource: "", tests: [test], required: [.init(word: "set -e", reason: "why")])
    func missing(_ code: String, _ outcome: TestResult.Outcome) -> [String]? {
        let run = SuiteOutcome.ran([TestResult(index: 0, test: test, outcome: outcome)], warnings: [])
        guard case .rejected(let missing, let passed) = ShellLanguage().requiring(exercise, in: code, run) else { return nil }
        #expect(missing.allSatisfy { $0.line == nil } && passed.count == 1, "the tests that passed go along")
        return missing.map(\.word)
    }
    #expect(missing("set -e\necho", .passed) == nil)
    #expect(missing("# set -e\necho", .passed) == ["set -e"])
    #expect(missing("# set -e\necho", .failed) == nil)
}

/// A rule with `pattern` looks for the expression, even across lines, and shows the word.
@Test func aRuleCanLookForAPattern() {
    func exercise(forbidden: [Exercise.WordRule] = [], required: [Exercise.WordRule] = []) -> Exercise {
        Exercise(id: "x", chapter: "c", language: .en, fileName: "x.rs", title: "", concept: "", kind: .write, summary: "",
                 hints: [], starter: "", solution: "", testSource: "", tests: [], forbidden: forbidden, required: required)
    }
    let twice = exercise(required: [.init(word: "f", reason: "why", pattern: #"\bf\([\s\S]*\bf\("#)])
    #expect(twice.missing(inCleaned: "f(1)\nf(2)").isEmpty)
    #expect(twice.missing(inCleaned: "f(1)\ng(2)").map(\.word) == ["f"])
    let shout = exercise(forbidden: [.init(word: "MAX", reason: "why", pattern: "[A-Z]{3}")])
    #expect(shout.violations(inCleaned: "ab\nABC").map(\.line) == [2])
}
