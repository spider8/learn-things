import Foundation
import LearnCore
import LearnUI
import ParsersCore
import Testing
@testable import CodeUI
@testable import DatabaseUI
@testable import GoUI
@testable import ParsersUI
@testable import ProjectionUI
@testable import RustUI

/// Trocar o idioma não apaga o que o aluno marcou, digitou ou posicionou e ainda não está no progresso.
@MainActor @Suite(.serialized) struct LanguageSwitchTests {
    private var launch: LaunchOptions {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return launch
    }

    @Test func aMarkedChoiceStaysMarked() throws {
        let app = try CodeUI.CourseModel(spec: .rust, language: .pt, route: nil, launch: launch, study: .none(.rust))
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.course.exercises.first { $0.kind == .predict })
        let picked = try #require(exercise.prediction?.options.last)
        app.session(exercise).choice = picked.id
        app.setLanguage(.en)
        let translated = try #require(app.course.exercise(id: exercise.id))
        #expect(translated.prediction?.options.contains { $0.id == picked.id } == true)
        #expect(app.session(translated).choice == picked.id)
        #expect(app.session(translated).answered == nil, "marcar não é responder")
    }

    @Test func thePlaygroundKeepsTheStudentsCode() throws {
        let app = try CodeUI.CourseModel(spec: .go, language: .pt, route: nil, launch: launch, study: .none(.go))
        defer { withExtendedLifetime(app) {} }
        let playground = try #require(app.playground as? SingleFilePlayground)
        app.setLanguage(.en)
        #expect(playground.code == playground.spec.samples.starter(.en), "um exemplo é o do idioma")
        playground.code = "package main\n\nfunc main() { println(42) }\n"
        app.setLanguage(.pt)
        #expect(playground.code.contains("println(42)"))
    }

    @Test func theBenchStaysOnTheStep() throws {
        let bench = BenchModel(language: .pt)
        bench.source = "1 + 2 *"
        bench.step = 3
        bench.setLanguage(.en)
        #expect(bench.step == 3)
        #expect(bench.source == "1 + 2 *")
    }

    @Test func theProjectorHasOneCamera() throws {
        let app = try ProjectionUI.CourseModel(language: .pt, route: "pocket", launch: launch, study: .none(.projection))
        app.lab.free.camera.azimuth = 77
        app.lab.guided.step = 6
        app.setLanguage(.en)
        #expect(app.lab.free.camera.azimuth == 77 && app.lab.guided.step == 6)
        app.lab.free.camera.azimuth = 12
        app.setLanguage(.pt)
        #expect(app.lab.free.camera.azimuth == 12)
    }

    @Test func whatThePocketDatabaseAnsweredIsTranslated() async throws {
        let app = try DatabaseUI.CourseModel(language: .pt, route: "pocket", launch: launch, study: .none(.database))
        let lab = app.lab
        for command in ["CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", ".fill t 3", "SELECT nope FROM t"] { await lab.run(command) }
        func words(_ lang: AppLanguage) -> [String] {
            lab.history.suffix(3).compactMap { entry in
                guard case .result(let result) = entry.outcome, let text = result.message ?? result.error else { return nil }
                return entry.words(text, in: lang)
            }
        }
        let here = words(.pt), there = words(.en)
        #expect(here.count == 3 && zip(here, there).allSatisfy { $0 != $1 }, "\(here) \(there)")

        let english = try DatabaseUI.CourseModel(language: .en, route: "pocket", launch: launch, study: .none(.database))
        for command in ["CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT)", ".fill t 3", "SELECT nope FROM t"] { await english.lab.run(command) }
        let first = english.lab.history.suffix(3).compactMap { entry -> String? in
            guard case .result(let result) = entry.outcome else { return nil }
            return result.message ?? result.error
        }
        #expect(there == first, "a tradução é o que o laboratório diria em inglês")
        withExtendedLifetime((app, english)) {}
    }
}
