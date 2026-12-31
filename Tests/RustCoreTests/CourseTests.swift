import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

/// Needs Rust installed: without it the tests that compile are skipped. Same path as the app, but
/// synchronous, because a global can't await.
let toolchain: RustToolchain? = RustToolchain.candidates().lazy.compactMap { url -> RustToolchain? in
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
    let process = Process()
    let pipe = Pipe()
    process.executableURL = url
    process.arguments = ["--version"]
    process.environment = RustToolchain.environment(for: url)
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let version = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0, version.hasPrefix("rustc ") else { return nil }
    return RustToolchain(rustc: url, version: version.trimmingCharacters(in: .whitespacesAndNewlines))
}.first
/// The course in both languages. Every test that looks at the content runs on both.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! RustLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// The shortcuts from before the common model, to keep the tests readable.
extension RustRunner {
    func run(_ code: String, fileName: String = "main.rs", stdin: String? = nil) async -> RunOutcome {
        await run(Program(code: code, fileName: fileName, stdin: stdin))
    }

    func test(_ exercise: Exercise, code: String) async -> SuiteOutcome {
        await test(exercise, code: code, course: courses[exercise.language]!)
    }
}
let allExercises = AppLanguage.allCases.flatMap { courses[$0]!.exercises }
/// Exercises with a file to write and tests to pass; prediction ones are left out.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise {
    /// `en/forno`: the same id exists in both languages.
    var tag: String { (language == .en ? "en/" : "pt/") + id }
}

@Suite struct CourseLoading {
    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = try #require(course.exercises.first { !$0.forbidden.isEmpty })
        let word = exercise.forbidden[0].word
        #expect(RustLanguage().violations(of: exercise, in: "// \(word)\nlet s = \"\(word)\";\nlet x = 1;").isEmpty)
        #expect(RustLanguage().violations(of: exercise, in: "let a = \(word)ar();\nlet b = x.\(word)();").map(\.line) == [2])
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

    /// The reason for a forbidden or required word shows up as a standalone sentence on the refusal card.
    @Test func ruleReasonsAreSentences() {
        for exercise in allExercises {
            for rule in exercise.forbidden + exercise.required {
                #expect(rule.reason.first?.isLowercase == false && rule.reason.hasSuffix("."), "\(exercise.tag) · \(rule.word): \(rule.reason)")
            }
        }
    }

    @Test func testNamesComeFromDocComments() {
        let cases = RustLanguage.parseTests("""
        use super::*;

        /// Soma dois números
        #[test]
        fn soma() {}

        #[test]
        #[should_panic]
        fn sem_titulo() {}
        """)
        #expect(cases == [TestCase(title: "Soma dois números", function: "soma"),
                          TestCase(title: "sem titulo", function: "sem_titulo")])
    }
}

@Suite(.serialized) struct Grading {
    /// The reference solution passes every test, along the same path the app uses.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = RustRunner(toolchain: toolchain!)
        let outcome = await runner.test(exercise, code: exercise.solution)
        guard case .ran(let results, let warnings) = outcome else {
            Issue.record("\(exercise.tag): the solution did not run: \(outcome)")
            return
        }
        // A warning in the solution shown, or in the test file, teaches nothing.
        #expect(warnings.isEmpty, "\(exercise.tag): \(warnings.map(\.rendered).joined(separator: "\n"))")
        for result in results where !result.passed {
            Issue.record("\(exercise.tag) · \(result.test.title): \(result.message ?? "") \(result.obtained ?? "") \(result.expected ?? "")")
        }
    }

    /// The starter code doesn't pass everything: the exercise has something to do.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func starterFails(_ exercise: Exercise) async {
        let runner = RustRunner(toolchain: toolchain!)
        let outcome = await runner.test(exercise, code: exercise.starter)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): the starting code of a writing exercise must compile")
            // The code cited in the concept is the first error, and a hint that says "O E0xxx diz…"
            // talks about an error the starting code produces (other hints may cite the error of a
            // wrong fix).
            let codes = errors.compactMap(\.code)
            if let cited = errorCode(in: exercise.concept) {
                #expect(codes.first == cited, "\(exercise.tag): o conceito cita \(cited), o rustc deu \(codes)")
            }
            // "O E0382 diz…" in Portuguese, "E0382 says…" in English.
            for hint in exercise.hints {
                let match = hint.firstMatch(of: /O (E0\d{3}) diz/)?.1 ?? hint.firstMatch(of: /(E0\d{3}) says/)?.1
                if let match {
                    let cited = String(match)
                    #expect(codes.contains(cited), "\(exercise.tag): a hint cites \(cited), rustc gave \(codes)")
                }
            }
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): the starting code already passes everything")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): only a refactoring exercise starts with a forbidden word")
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
    }

    /// Wrong but plausible answers, in `WrongAnswers/<idioma>/<exercício>/`, must not pass. Both
    /// languages have the same file names and the same wrong idea; an English answer that doesn't
    /// even compile would prove nothing, so it has to compile whenever the Portuguese one does.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = RustRunner(toolchain: toolchain!)
        var checked = 0
        let dir = folder.appendingPathComponent(language.rawValue)
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) has no exercise")
            let other = language == .pt ? AppLanguage.en : .pt
            let mirror = try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("\(other.rawValue)/\(id)").path)
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".rs") }
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".rs") }), "\(id): the wrong answers of the two languages differ")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent("\(id)/\(file)"), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code)
                switch outcome {
                case .ran(let results, _):
                    let allPassed = results.allSatisfy(\.passed)
                    #expect(!allPassed, "\(language.rawValue)/\(id)/\(file) passed every test")
                case .compileFailed(let errors):
                    #expect(exercise.kind == .fix, "\(language.rawValue)/\(id)/\(file) nem compila: \(errors.map(\.message))")
                case .rejected:
                    break
                case .failed(let message):
                    Issue.record("\(language.rawValue)/\(id)/\(file): \(message)")
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }

    /// Correct answers that differ from the solution, in `RightAnswers/<idioma>/<exercício>/`, must
    /// pass: they prove that a rule about the code's text doesn't reject someone who got it right
    /// another way.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func rightAnswersAreAccepted(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("RightAnswers")
        let runner = RustRunner(toolchain: toolchain!)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent((language == .pt ? AppLanguage.en : .pt).rawValue)
        func files(_ url: URL) throws -> Set<String> {
            Set(try FileManager.default.subpathsOfDirectory(atPath: url.path).filter { $0.hasSuffix(".rs") })
        }
        let answers = try files(dir)
        #expect(try !answers.isEmpty && answers == files(other), "the right answers of the two languages differ")
        for file in answers.sorted() {
            let id = (file as NSString).deletingLastPathComponent
            let exercise = try #require(courses[language]!.exercise(id: id), "RightAnswers/\(language.rawValue)/\(id) has no exercise")
            let code = try String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8)
            let outcome = await runner.test(exercise, code: code)
            guard case .ran(let results, _) = outcome, results.allSatisfy(\.passed) else {
                Issue.record("\(language.rawValue)/\(file) foi recusada: \(outcome)")
                continue
            }
        }
    }
}

/// The right answer of each prediction is what rustc really does with the program.
@Suite(.serialized) struct Predictions {
    @Test(.enabled(if: toolchain != nil), arguments: predictions)
    func answerMatchesTheCompiler(_ exercise: Exercise) async throws {
        let expect = try #require(exercise.prediction?.expect)
        let outcome = await RustRunner(toolchain: toolchain!).run(exercise.starter, fileName: exercise.fileName)
        if let code = expect.error {
            #expect(outcome.errors.first?.code == code,
                    "\(exercise.tag): esperava \(code), veio \(outcome.errors.map { $0.code ?? $0.message })")
        } else {
            let process = try #require(outcome.process, "\(exercise.tag) did not compile: \(outcome.errors.map(\.message))")
            if expect.panics == true {
                #expect(outcome.panic != nil, "\(exercise.tag) should have panicked")
            } else {
                #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
                #expect(process.status == 0)
            }
        }
    }
}

/// The first error code (`E0277`) a text cites.
func errorCode(in text: String) -> String? {
    text.firstMatch(of: /E0\d{3}/).map { String($0.output) }
}

/// Every chapter example does what the text promises: it compiles and runs without errors, panics
/// when it's `should_panic`, and doesn't compile when it's `compile_fail`.
@Suite(.serialized) struct ChapterExamples {
    static func examples(_ language: AppLanguage) -> [(chapter: String, index: Int, example: CodeExample)] {
        courses[language]!.chapters.flatMap { chapter in
            RustLanguage().examples(in: chapter.text).enumerated().map { (chapter.id, $0.offset + 1, $0.element) }
        }
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = RustRunner(toolchain: toolchain!)
        var ran = 0
        for (chapter, index, example) in Self.examples(language) where example.runnable {
            let outcome = await runner.run(example.source)
            let name = "\(language.rawValue)/\(chapter), exemplo \(index)"
            switch example.mode {
            case .compileFail:
                #expect(!outcome.ran, "\(name) should not compile")
                if let code = example.expectedError {
                    #expect(outcome.errors.first?.code == code,
                            "\(name): esperava \(code), veio \(outcome.errors.map { $0.code ?? $0.message })")
                }
            case .run:
                guard let process = outcome.process else {
                    Issue.record("\(name) did not compile: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
                    continue
                }
                if example.panics {
                    #expect(outcome.panic != nil, "\(name) should have panicked")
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
