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

    private static let playgrounds: [CourseSpec] = [.go, .shell, .rust]

    /// O texto do Rascunho, venha ele num arquivo só ou no projeto do Rust.
    private func text(_ app: CodeUI.CourseModel) -> String {
        (app.playground as? SingleFilePlayground)?.code ?? (app.playground as? Playground)?.code ?? ""
    }

    private func write(_ text: String, in app: CodeUI.CourseModel) {
        (app.playground as? SingleFilePlayground)?.code = text
        (app.playground as? Playground)?.code = text
    }

    /// Enquanto o aluno não escreve no Rascunho do outro idioma, o de lá é o de cá, a cada troca, e não só na primeira.
    @Test(arguments: 0..<3) func thePlaygroundFollowsTheStudent(_ index: Int) throws {
        let app = try CodeUI.CourseModel(spec: Self.playgrounds[index], language: .pt, route: nil, launch: launch, study: .none(Self.playgrounds[index].id))
        defer { withExtendedLifetime(app) {} }
        // Uma troca antes de escrever: o exemplo que fica guardado lá não é código do aluno.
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
        #expect(text(app) == "versão 2", "o inglês só tinha a cópia da versão 1")
        // Escrever deste lado também vale do outro.
        write("version 3", in: app)
        app.setLanguage(.pt)
        #expect(text(app) == "version 3")
        // Um exemplo não vai, e não apaga o que está lá.
        app.playground.reset()
        app.setLanguage(.en)
        #expect(text(app) == "version 3")
    }

    /// Um exemplo que o aluno confirmou no lugar do próprio código é escolha dele: não some na volta, e o código que ele
    /// deixou continua no outro idioma.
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
        choose(2) // Do primeiro para o segundo o app já não pergunta.
        let chosen = text(app)
        #expect(app.playground.holdsOnlyAnExample && chosen != "mine")
        app.setLanguage(.en)
        #expect(text(app) == "mine")
        app.setLanguage(.pt)
        #expect(text(app) == chosen)

        // Mexer no exemplo não apaga o programa que ficou no outro idioma, nem o contrário.
        write(chosen + "// meu", in: app)
        app.setLanguage(.en)
        #expect(text(app) == "mine")
        write("mine 2", in: app)
        app.setLanguage(.pt)
        #expect(text(app) == chosen + "// meu")
        app.setLanguage(.en)
        #expect(text(app) == "mine 2")
    }

    /// Com código próprio nos dois idiomas, cada um fica com o seu, como num progresso de antes desta versão.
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

        // Iguais nos dois, e depois mexidos em separado, com o app fechado no meio.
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
        #expect(there == first, "a tradução é o que o laboratório diria em inglês")
        withExtendedLifetime((app, english)) {}
    }
}
