import Foundation
import LearnCore
import LearnUI
import Observation
import ParsersCore

extension ProgressStore {
    /// Saves the active screen to reopen there and feed the Overview recents list.
    func visit(_ route: Route, at date: Date = .now) {
        visit(route.key, recent: route != .overview, at: date)
    }
}

/// Shared course state: exercises, guide, JS runtime, runner, workbench, and active language.
@MainActor
@Observable
final class CourseModel {
    private(set) var language: AppLanguage
    private(set) var book: ExerciseBook
    private(set) var guide: Guide
    let engine: GuideEngine
    private(set) var sources: RuntimeSources
    private(set) var library: ScannerLibrary
    private(set) var demos: DemoContent
    private(set) var librarySource: LibrarySource
    private(set) var runner: ExerciseRunner
    let progress: ProgressStore
    /// O diário de estudo: cada curso conta as dicas, as soluções abertas, os acertos e os erros.
    let study: CourseStudy
    let bench: BenchModel
    /// A expressão do laboratório de Pratt, que as três disputas do mesmo capítulo também escolhem.
    var prattExpression = "1 + 2 * 3 ^ 2 ^ 2 - 4"
    var prattOperators = OperatorTable.standard
    /// Confirmation prompt to reset progress, triggered from the app menu or sidebar footer.
    var confirmingReset = false
    /// Os grupos de exercícios abertos na barra lateral. Trocar de curso refaz a barra, e no `@State` dela eles
    /// voltavam fechados.
    var openModules: Set<Int> = [0]
    private var sessions: [String: ExerciseSession] = [:]

    init(language: AppLanguage, launch: LaunchOptions, study: CourseStudy) throws {
        self.language = language
        self.study = study
        let dir = ResourceLocator.directory(for: language)
        let loadedSources: RuntimeSources
        do {
            book = try ExerciseBook.load(from: dir)
            guide = try Guide.load(from: dir)
            engine = try GuideEngine(jsDirectory: ResourceLocator.jsDirectory, language: language)
            loadedSources = try RuntimeSources.load(for: language)
            sources = loadedSources
            library = try ScannerLibrary.load(from: dir)
            demos = try DemoContent.load(from: dir)
        } catch {
            throw CourseResourceError(dir, error)
        }
        runner = ExerciseRunner(sources: loadedSources, language: language)
        librarySource = LibrarySource(text: loadedSources.scannerTypeScript, language: language)
        progress = ProgressStore(language: language, launch: launch)
        bench = BenchModel(language: language)
    }

    func t(_ en: String, _ pt: String) -> String {
        language.t(en, pt)
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        let dir = ResourceLocator.directory(for: newLanguage)
        do {
            let newBook = try ExerciseBook.load(from: dir)
            let newGuide = try Guide.load(from: dir)
            let newSources = try RuntimeSources.load(for: newLanguage)
            let newLibrary = try ScannerLibrary.load(from: dir)
            let newDemos = try DemoContent.load(from: dir)
            progress.switchLanguage(to: newLanguage)
            engine.setLanguage(newLanguage)
            bench.setLanguage(newLanguage)
            book = newBook
            guide = newGuide
            sources = newSources
            library = newLibrary
            demos = newDemos
            runner = ExerciseRunner(sources: newSources, language: newLanguage)
            librarySource = LibrarySource(text: newSources.scannerTypeScript, language: newLanguage)
            language = newLanguage
            let left = sessions
            sessions.removeAll()
            for (id, old) in left {
                old.cancelPending()
                if old.isUnfinished, let exercise = newBook.exercise(id: id) { session(for: exercise).takeOver(from: old) }
            }
        } catch {
            return  // Sem o conteúdo do outro idioma, o curso fica no atual, como os outros cursos.
        }
    }

    func session(for exercise: Exercise) -> ExerciseSession {
        if let s = sessions[exercise.id] { return s }
        let s = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = s
        return s
    }

    /// `-test starter`, `-test solution` ou `-test <arquivo>`: o exercício aberto por `-route`
    /// já aparece com aquele código e os testes rodando. Serve para conferir as telas de
    /// resultado sem clicar; o progresso vai para a pasta temporária do `ProgressStore`.
    func runAtLaunch(_ what: String, on route: Route) {
        guard case .exercise(let id) = route, let exercise = book.exercise(id: id) else { return }
        let session = session(for: exercise)
        switch what {
        case "starter": session.resetToStarter()
        case "solution": session.loadSolution()
        default:
            guard let code = try? String(contentsOfFile: what, encoding: .utf8) else { return }
            session.code = code
        }
        session.runTests()
    }

    /// Resets the current language's progress to first-launch state.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        progress.resetAll()
        progress.flush()
        study.progressWasReset()
    }

    /// O exercício aberto está sempre à vista na barra lateral.
    func showModule(of route: Route) {
        if case .exercise(let id) = route, let exercise = book.exercise(id: id) { openModules.insert(exercise.module) }
    }

    /// Analysis of the current calc.gram, or its syntax error.
    var grammarAnalysis: Result<GrammarAnalysis, any Error> {
        Result { try GrammarAnalysis(source: progress.grammar, language: language) }
    }

    /// "6 rules · 1 warning", for the sidebar and Grammar screen.
    var grammarSummary: String {
        guard case .success(let a) = grammarAnalysis else { return t("syntax error", "erro de sintaxe") }
        let problems = a.problemCount
        let rules = a.rules.count == 1 ? t("1 rule", "1 regra") : t("\(a.rules.count) rules", "\(a.rules.count) regras")
        if problems == 0 {
            return rules + t(" · no warnings", " · nenhum aviso")
        }
        let warn = problems == 1 ? t("1 warning", "1 aviso") : t("\(problems) warnings", "\(problems) avisos")
        return rules + " · " + warn
    }

    /// Screen title and section for the navigation bar and recents list.
    func isRead(_ chapter: String) -> Bool { progress.state.visitedChapters.contains(chapter) }

    func setChapterRead(_ id: String, _ read: Bool) {
        progress.setRead(id, read)
        if read { study.read(Route.chapter(id).key) }
    }

    /// Os capítulos e os exercícios na ordem da barra lateral, em que os exercícios vêm antes das
    /// ferramentas e da referência.
    var path: [CourseStep] {
        func chapters(_ sections: [NavSection]) -> [CourseStep] {
            sections.flatMap(\.items).filter { if case .chapter = $0.route { true } else { false } }
                .map { CourseStep(key: $0.route.key, title: $0.title) }
        }
        return chapters(Catalog.readingSections(for: language))
            + book.modules.indices.flatMap { book.exercises(inModule: $0) }.map { CourseStep(key: Route.exercise($0.id).key, title: $0.title) }
            + chapters(Catalog.toolSections(for: language))
    }

    func title(of route: Route) -> String {
        switch route {
        case .overview: t("Overview", "Visão geral")
        case .exercise(let id): book.exercise(id: id)?.title ?? ""
        default: Catalog.item(for: route, language: language)?.item.title ?? ""
        }
    }

    func section(of route: Route) -> String? {
        switch route {
        case .overview: nil
        case .exercise(let id): book.exercise(id: id).map { t("Exercises › ", "Exercícios › ") + book.modules[$0.module] }
        default: Catalog.item(for: route, language: language)?.section.title
        }
    }

    /// Breadcrumb path segments preceding the screen title, so every level shares the same separator.
    func sectionParts(of route: Route) -> [String] {
        switch route {
        case .overview: []
        case .exercise(let id):
            book.exercise(id: id).map { [t("Exercises", "Exercícios"), book.modules[$0.module]] } ?? []
        default:
            Catalog.item(for: route, language: language).map { [$0.section.title] } ?? []
        }
    }
}
