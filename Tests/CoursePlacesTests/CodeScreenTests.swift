import CodeCore
import Foundation
import LearnCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import ShellUI

/// O que a tela de um exercício diz depois de testar, sem abrir a janela.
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

    @Test(.timeLimit(.minutes(1))) func oneTestReadsInTheSingular() async throws {
        for (language, text) in [(AppLanguage.pt, "O teste falhou."), (.en, "The test failed.")] {
            let (app, session) = try await session("echo x\n", language: language)
            withExtendedLifetime(app) { #expect(session.resultText == text) }
        }
        #expect(AppLanguage.pt.tests(0, of: 1) == "0 de 1 teste")
        #expect(AppLanguage.en.tests(1, of: 2) == "1 of 2 tests")
    }

    @Test(.timeLimit(.minutes(1))) func emptyFileSaysSo() async throws {
        let (app, session) = try await session(" \n\n", language: .pt)
        withExtendedLifetime(app) {
            #expect(session.emptyFile)
            #expect(session.results.isEmpty)
            #expect(session.resultText == "O arquivo está vazio.")
        }
    }

    @Test(.timeLimit(.minutes(1))) func restoringForgetsTheResult() async throws {
        let (app, session) = try await session("echo x\n", language: .pt)
        withExtendedLifetime(app) {
            session.resetToStarter()
            #expect(session.resultText == nil)
            #expect(session.results.isEmpty)
            #expect(session.code == session.exercise.starter)
        }
    }

    @Test func vetRefusalIsNotACompileError() {
        let vet = [Diagnostic(id: 0, level: .error, source: .checker, message: "x")]
        #expect(CourseSpec.go.pill(forRejected: vet)(.pt) == "Defeito provável")
        #expect(CourseSpec.go.pill(forRejected: [Diagnostic(id: 0, level: .error, message: "x")])(.pt) == "Não compila")
        #expect(CourseSpec.go.summary(ofRejected: vet)(.en).hasPrefix("The code compiles"))
    }
}
