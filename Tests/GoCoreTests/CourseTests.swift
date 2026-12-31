import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

/// Needs Go installed: without it the tests that compile are skipped. The same path as the app, but
/// synchronous, because a global can't await.
let toolchain: GoToolchain? = GoToolchain.candidates().lazy.compactMap { url -> GoToolchain? in
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
    let process = Process()
    let pipe = Pipe()
    process.executableURL = url
    process.arguments = ["version"]
    process.environment = GoToolchain.environment(for: url)
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let version = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0, version.hasPrefix("go version ") else { return nil }
    let found = GoToolchain(go: url, version: version.trimmingCharacters(in: .whitespacesAndNewlines))
    return found.isSupported ? found : nil
}.first
/// The course in both languages. Every test that looks at the content runs on both.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! GoLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// The shortcut from before the shared model, so the tests stay readable.
extension GoRunner {
    func test(_ exercise: Exercise, code: String) async -> SuiteOutcome {
        await test(exercise, code: code, course: courses[exercise.language]!)
    }
}
let allExercises = AppLanguage.allCases.flatMap { courses[$0]!.exercises }
/// Exercises with a file to write and tests to pass; prediction ones are left out.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise {
    /// `en/dividir`: the same id exists in both languages.
    var tag: String { language.rawValue + "/" + id }
}

@Suite struct CourseLoading {
    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = try #require(course.exercises.first { !$0.forbidden.isEmpty })
        let word = exercise.forbidden[0].word
        #expect(GoLanguage().violations(of: exercise, in: "// \(word)\ns := \"\(word)\"\nx := 1").isEmpty)
        #expect(GoLanguage().violations(of: exercise, in: "a := \(word)ar()\nb := x.\(word)(1)").map(\.line) == [2])
    }

    /// The app doesn't show the test file: a statement or a hint can't tell the learner to read it.
    @Test func instructionsDoNotCiteTheTestFile() {
        for exercise in allExercises {
            #expect(!([exercise.summary] + exercise.hints).contains { $0.contains("_test.go") }, "\(exercise.tag)")
        }
    }

    /// The reason for a forbidden or required word shows up as a standalone sentence on the refusal card.
    @Test func ruleReasonsAreSentences() {
        for exercise in allExercises {
            for rule in exercise.forbidden + exercise.required {
                #expect(rule.reason.first?.isLowercase == false && rule.reason.hasSuffix("."), "\(exercise.tag) · \(rule.word): \(rule.reason)")
            }
        }
    }

    /// The tests `go test` is going to run are all the ones the app lists.
    @Test func everyTestFunctionIsListed() {
        for exercise in graded {
            let declared = exercise.testSource.matches(of: /(?m)^func (Test\w*)\(/).map { String($0.output.1) }
            #expect(declared == exercise.tests.map(\.function), "\(exercise.tag)")
        }
    }

    @Test func testNamesComeFromComments() {
        let cases = GoLanguage.parseTests("""
        package main

        import "testing"

        // Soma dois números
        func TestSoma(t *testing.T) {}

        func TestSemTitulo(t *testing.T) {}

        func ajuda() {}
        """)
        #expect(cases == [TestCase(title: "Soma dois números", function: "TestSoma"),
                          TestCase(title: "SemTitulo", function: "TestSemTitulo")])
    }

    /// The correct answer in the predictions moves around: every position is correct in some, and
    /// none in more than a third, or else always picking the same one scores.
    @Test(arguments: AppLanguage.allCases)
    func answerPositionsVary(_ language: AppLanguage) {
        let prediction = courses[language]!.exercises.compactMap(\.prediction)
        let positions = prediction.compactMap { p in p.options.firstIndex { $0.id == p.answer } }
        let counts = Dictionary(grouping: positions, by: \.self).mapValues(\.count)
        let fewest = prediction.map(\.options.count).min() ?? 0
        #expect(Set(counts.keys).isSuperset(of: 0..<fewest), "\(language): right positions \(counts)")
        #expect(counts.values.allSatisfy { $0 * 3 <= positions.count }, "\(language): right positions \(counts)")
    }
}

@Suite(.serialized) struct Grading {
    /// The reference solution passes every test, along the same path the app uses.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = GoRunner(toolchain: toolchain!, language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.solution)
        guard case .ran(let results, _) = outcome else {
            Issue.record("\(exercise.tag): the solution did not run: \(outcome)")
            return
        }
        for result in results where !result.passed {
            Issue.record("\(exercise.tag) · \(result.test.title): \(result.message ?? "") \(result.obtained ?? "") \(result.expected ?? "")")
        }
    }

    /// The starter code doesn't pass everything: the exercise has something to do.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func starterFails(_ exercise: Exercise) async {
        let runner = GoRunner(toolchain: toolchain!, language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.starter)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): the starting code of a writing exercise must compile")
            // The first error the learner sees has an explanation.
            #expect(errors.first.flatMap { GoLanguage().glossary(for: $0, in: exercise.language) } != nil, "\(exercise.tag): no explanation for \(errors.first?.message ?? "")")
            // A hint that cites the message ("O compilador diz `…`", "The compiler says `…`") talks
            // about the error the code gives.
            for hint in exercise.hints {
                if let match = hint.firstMatch(of: /(?:O (?:compilador|go vet) diz|(?:The compiler|go vet) says) `([^`]+)`/) {
                    let cited = String(match.1)
                    #expect(errors.contains { $0.message.contains(cited) },
                            "\(exercise.tag): uma dica cita \(cited), veio \(errors.map(\.message))")
                }
            }
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): the starting code already passes everything")
            #expect(exercise.kind != .fix, "\(exercise.tag): a Make it compile starts without compiling")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): only a refactoring exercise starts with a forbidden word")
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
    }

    /// Wrong but plausible answers, in `WrongAnswers/<idioma>/<exercício>/`, can't pass. Both
    /// languages have the same ones, with the same file names.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = GoRunner(toolchain: toolchain!, language: language)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent(language == .pt ? "en" : "pt")
        var checked = 0
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) where !id.hasPrefix(".") {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) has no exercise")
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".go") }
            let mirror = (try? FileManager.default.contentsOfDirectory(atPath: other.appendingPathComponent(id).path)) ?? []
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".go") }), "\(id): the wrong answers of the two languages do not match")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent(id).appendingPathComponent(file), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code)
                if case .ran(let results, _) = outcome, results.allSatisfy(\.passed) {
                    Issue.record("\(language.rawValue)/\(id)/\(file) passed every test")
                }
                if case .compileFailed(let errors) = outcome {
                    Issue.record("\(language.rawValue)/\(id)/\(file) does not even compile, so it tests nothing: \(errors.map(\.message))")
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }
}

/// The correct answer of each prediction is what Go actually does with the program.
@Suite(.serialized) struct Predictions {
    @Test(.enabled(if: toolchain != nil), arguments: predictions)
    func answerMatchesTheCompiler(_ exercise: Exercise) async throws {
        let expect = try #require(exercise.prediction?.expect)
        let outcome = await GoRunner(toolchain: toolchain!, language: exercise.language).run(exercise.starter, fileName: exercise.fileName)
        if let error = expect.error {
            #expect(outcome.errors.first?.message.contains(error) == true,
                    "\(exercise.tag): esperava \(error), veio \(outcome.errors.map(\.message))")
        } else {
            let process = try #require(outcome.process, "\(exercise.tag) did not compile: \(outcome.errors.map(\.message))")
            if expect.panics == true {
                let panic = try #require(outcome.panic, "\(exercise.tag) should have panicked")
                if let text = expect.panic {
                    #expect(panic.message.contains(text), "\(exercise.tag): panic \(panic.message)")
                }
            } else {
                #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
                #expect(process.status == 0)
            }
        }
    }
}

/// Every chapter example does what the text promises: it compiles and runs without errors, panics
/// when it is `should_panic`, doesn't compile when it is `compile_fail`, and only `go vet`
/// complains when it is `aviso`.
@Suite(.serialized) struct ChapterExamples {
    static func examples(_ language: AppLanguage) -> [(chapter: String, index: Int, example: CodeExample)] {
        courses[language]!.chapters.flatMap { chapter in
            GoLanguage().examples(in: chapter.text).enumerated().map { (chapter.id, $0.offset + 1, $0.element) }
        }
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = GoRunner(toolchain: toolchain!, language: language)
        var ran = 0
        for (chapter, index, example) in Self.examples(language) where example.runnable {
            let outcome = await runner.run(example: example, course: courses[language]!)
            let name = "\(language.rawValue)/\(chapter), exemplo \(index)"
            switch example.mode {
            case .compileFail:
                #expect(!outcome.ran, "\(name) should not compile")
                if let text = example.expectedError {
                    #expect(outcome.errors.first?.message.contains(text) == true,
                            "\(name): esperava \(text), veio \(outcome.errors.map(\.message))")
                }
            case .run:
                guard let process = outcome.process else {
                    Issue.record("\(name) did not compile: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
                    continue
                }
                if example.panics {
                    #expect(outcome.panic != nil, "\(name) should have panicked")
                } else if example.fails {
                    #expect(process.stderr.contains("WARNING: DATA RACE"), "\(name): no race, \(process.stderr)")
                } else {
                    #expect(process.status == 0 && !process.timedOut, "\(name) ended with \(process.status): \(process.stderr)")
                }
                #expect(outcome.warnings.isEmpty != example.warns, "\(name): avisos \(outcome.warnings.map(\.message))")
            case .display:
                break
            }
            ran += 1
        }
        #expect(ran > 0)
    }
}
