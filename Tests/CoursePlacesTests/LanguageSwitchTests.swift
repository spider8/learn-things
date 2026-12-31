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
@testable import ShellUI

/// Switching language doesn't erase what the learner marked, typed or positioned and isn't in the
/// progress yet.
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
        #expect(app.session(translated).answered == nil, "marking is not answering")
    }

    private static let playgrounds: [CourseSpec] = [.go, .shell, .rust]

    /// The Playground's text, whether it comes from a single file or from the Rust project.
    private func text(_ app: CodeUI.CourseModel) -> String {
        (app.playground as? SingleFilePlayground)?.code ?? (app.playground as? Playground)?.code ?? ""
    }

    private func write(_ text: String, in app: CodeUI.CourseModel) {
        (app.playground as? SingleFilePlayground)?.code = text
        (app.playground as? Playground)?.code = text
    }

    /// As long as the learner doesn't write in the other language's Playground, what's there is
    /// what's here, on every switch, not just the first.
    @Test(arguments: 0..<3) func thePlaygroundFollowsTheStudent(_ index: Int) throws {
        let app = try CodeUI.CourseModel(spec: Self.playgrounds[index], language: .pt, route: nil, launch: launch, study: .none(Self.playgrounds[index].id))
        defer { withExtendedLifetime(app) {} }
        // A switch before writing: the sample stored over there isn't the learner's code.
        let example = text(app)
        app.setLanguage(.en)
        #expect(app.playground.holdsOnlyAnExample)
        app.setLanguage(.pt)
        #expect(text(app) == example)

        write("versão 1", in: app)
        app.setLanguage(.en)
        #expect(text(app) == "versão 1")
        app.setLanguage(.pt)
        write("versão 2", in: app)
        app.setLanguage(.en)
        #expect(text(app) == "versão 2", "English only had the copy from version 1")
        // Writing on this side counts on the other too.
        write("version 3", in: app)
        app.setLanguage(.pt)
        #expect(text(app) == "version 3")
        // A sample doesn't carry over, and doesn't erase what's there.
        app.playground.reset()
        app.setLanguage(.en)
        #expect(text(app) == "version 3")
    }

    /// A sample the learner confirmed in place of their own code is their choice: it doesn't vanish
    /// on the way back, and the code they left stays in the other language.
    @Test(arguments: 0..<3) func aChosenExampleStays(_ index: Int) throws {
        let app = try CodeUI.CourseModel(spec: Self.playgrounds[index], language: .en, route: nil, launch: launch, study: .none(Self.playgrounds[index].id))
        defer { withExtendedLifetime(app) {} }
        func choose(_ number: Int) {
            if let rust = app.playground as? Playground { return rust.open(rust.experiments[number].workspace) }
            let single = app.playground as! SingleFilePlayground, sample = single.spec.samples.all(in: app.language)[number]
            single.open(sample.code, input: sample.input, arguments: sample.arguments)
        }
        write("mine", in: app)
        app.setLanguage(.pt)
        #expect(text(app) == "mine")
        choose(1)
        choose(2) // From the first to the second the app no longer asks.
        let chosen = text(app)
        #expect(app.playground.holdsOnlyAnExample && chosen != "mine")
        app.setLanguage(.en)
        #expect(text(app) == "mine")
        app.setLanguage(.pt)
        #expect(text(app) == chosen)

        // Editing the sample doesn't erase the program left in the other language, or vice versa.
        write(chosen + "// meu", in: app)
        app.setLanguage(.en)
        #expect(text(app) == "mine")
        write("mine 2", in: app)
        app.setLanguage(.pt)
        #expect(text(app) == chosen + "// meu")
        app.setLanguage(.en)
        #expect(text(app) == "mine 2")
    }

    /// With their own code in both languages, each keeps its own, as in progress from before this version.
    @Test(arguments: 0..<3) func thePlaygroundNeverErasesTheOtherLanguages(_ index: Int) throws {
        let spec = Self.playgrounds[index]
        let folder = FileManager.default.temporaryDirectory.appending(path: "rascunho-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let pt = folder.appending(path: "progresso.json"), en = folder.appending(path: "progress-en.json")
        func open(_ url: URL, _ language: AppLanguage) -> (CodeUI.ProgressStore, any CoursePlayground) {
            let progress = CodeUI.ProgressStore(url: url)
            return (progress, spec.makePlayground(progress, language))
        }
        func text(_ playground: any CoursePlayground) -> String {
            (playground as? SingleFilePlayground)?.code ?? (playground as? Playground)?.code ?? ""
        }
        for (url, language, code) in [(pt, AppLanguage.pt, "o meu"), (en, .en, "mine")] {
            let (progress, playground) = open(url, language)
            playground.open(code)
            progress.flush()
        }
        let (progress, playground) = open(pt, .pt)
        func change(to language: AppLanguage) {
            progress.switchFile(to: language == .pt ? pt : en)
            playground.reload(language: language, carriesWork: true)
        }
        change(to: .en)
        #expect(text(playground) == "mine")
        change(to: .pt)
        #expect(text(playground) == "o meu")

        // The same in both, and then edited separately, with the app closed in between.
        playground.open("igual")
        progress.flush()
        for (url, language) in [(pt, AppLanguage.pt), (en, .en)] {
            let (progress, playground) = open(url, language)
            playground.open(language == .pt ? "só aqui" : "only here")
            progress.flush()
        }
        let (again, reopened) = open(en, .en)
        again.switchFile(to: pt)
        reopened.reload(language: .pt, carriesWork: true)
        #expect(text(reopened) == "só aqui")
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
        #expect(there == first, "the translation is what the lab would say in English")
        withExtendedLifetime((app, english)) {}
    }
}
