import CodeCore
import Foundation
import LearnCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import ShellUI

/// What an exercise screen says after testing, without opening the window.
@MainActor @Suite(.serialized) struct CodeScreenTests {
    private func session(_ code: String, language: AppLanguage) async throws -> (app: CodeUI.CourseModel, session: ExerciseSession) {
        let file = LearnResources.temporary("screen-\(UUID().uuidString).sh")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try code.write(to: file, atomically: true, encoding: .utf8)
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = file.path
        let app = try CodeUI.CourseModel(spec: .shell, language: language, route: "exercise:ola", launch: launch, study: .none(.shell))
        let session = app.session(try #require(app.currentExercise))
        while !session.finishedOnce { try await Task.sleep(for: .milliseconds(20)) }
        return (app, session)
    }

    @Test func oneTestReadsInTheSingular() async throws {
        for (language, text) in [(AppLanguage.pt, "O teste falhou."), (.en, "The test failed.")] {
            let (app, session) = try await session("echo x\n", language: language)
            withExtendedLifetime(app) { #expect(session.resultText == text) }
        }
        #expect(AppLanguage.pt.tests(0, of: 1) == "0 de 1 teste")
        #expect(AppLanguage.en.tests(1, of: 2) == "1 of 2 tests")
    }

    @Test func emptyFileSaysSo() async throws {
        let (app, session) = try await session(" \n\n", language: .pt)
        withExtendedLifetime(app) {
            #expect(session.emptyFile)
            #expect(session.results.isEmpty)
            #expect(session.resultText == "O arquivo está vazio.")
        }
    }

    @Test func restoringForgetsTheResult() async throws {
        let (app, session) = try await session("echo x\n", language: .pt)
        withExtendedLifetime(app) {
            session.resetToStarter()
            #expect(session.resultText == nil)
            #expect(session.results.isEmpty)
            #expect(session.code == session.exercise.starter)
        }
    }

    /// A required word is missing: the tests that passed count and show up, and the exercise doesn't close.
    @Test func aMissingWordKeepsTheTestsThatPassed() async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: .shell, language: .pt, route: nil, launch: launch, study: .none(.shell))
        let base = try #require(app.course.exercise(id: "ola"))
        let exercise = CodeCore.Exercise(id: base.id, chapter: base.chapter, language: .pt, fileName: base.fileName, title: base.title, concept: "",
                                         kind: .fix, summary: "", hints: [], starter: "", solution: base.solution, testSource: "", tests: base.tests,
                                         required: [.init(word: "set -e", reason: "porque sim")])
        await app.findToolchain()
        let session = ExerciseSession(exercise: exercise, app: app)
        session.code = base.solution
        session.runTests()
        while !session.finishedOnce { try await Task.sleep(for: .milliseconds(20)) }
        #expect(session.violations?.map(\.word) == ["set -e"])
        #expect(session.passedCount == exercise.tests.count && !session.allPassed)
        #expect(app.progress.progress(exercise.id).passed == exercise.tests.count && !app.progress.progress(exercise.id).solved)
        #expect(session.resultText?.hasPrefix("Os testes passam, mas falta `set -e`") == true)
        withExtendedLifetime(app) {}
    }

    @Test func rulesWithTheSameReasonShareIt() {
        let rules = ["for", "while", "until"].map { CodeCore.Exercise.WordRule(word: $0, reason: "a") } + [.init(word: "wc", reason: "b")]
        let groups = ExerciseInspector.grouped(rules)
        #expect(groups.map(\.words) == [["for", "while", "until"], ["wc"]] && groups.map(\.reason) == ["a", "b"])
    }

    @Test func vetRefusalIsNotACompileError() {
        let vet = [Diagnostic(id: 0, level: .error, source: .checker, message: "x")]
        #expect(CourseSpec.go.pill(forRejected: vet)(.pt) == "Defeito provável")
        #expect(CourseSpec.go.pill(forRejected: [Diagnostic(id: 0, level: .error, message: "x")])(.pt) == "Não compila")
        #expect(CourseSpec.go.summary(ofRejected: vet)(.en).hasPrefix("The code compiles"))
    }
}
