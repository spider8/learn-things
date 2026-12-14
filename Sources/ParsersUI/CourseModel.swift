import Foundation
import LearnCore
import LearnUI
import Observation
import ParsersCore

/// O que fica salvo de cada exercício.
struct ExerciseProgress: Codable, Equatable {
    var code: String?
    var solved = false
    var passed = 0
    var total = 0
    var hintsShown = 0
    var tryInput: String?
    var sawSolution = false
}

struct SavedState: Codable {
    var exercises: [String: ExerciseProgress] = [:]
    var visitedChapters: Set<String> = []
    var autoRun = true
    var lastRoute: String?
    /// O calc.gram editado na tela Gramática; nil é o original.
    var grammar: String?
    /// Telas abertas por último, a mais recente primeiro.
    var recent: [Visit] = []

    struct Visit: Codable, Equatable {
        let route: String
        let at: Date
    }

    init() {}

    /// Campo que falta no arquivo fica com o valor padrão: um progresso salvo por uma versão
    /// anterior do app continua valendo quando o estado ganha campos novos.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        visitedChapters = try c.decodeIfPresent(Set<String>.self, forKey: .visitedChapters) ?? []
        autoRun = try c.decodeIfPresent(Bool.self, forKey: .autoRun) ?? true
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        grammar = try c.decodeIfPresent(String.self, forKey: .grammar)
        recent = try c.decodeIfPresent([Visit].self, forKey: .recent) ?? []
    }
}

/// Progresso em ~/Library/Application Support/LearnThings/parsers/, um arquivo por idioma.
@MainActor
@Observable
final class ProgressStore {
    private(set) var state: SavedState
    private(set) var language: AppLanguage
    @ObservationIgnored private let file: ProgressFile<SavedState>

    init(language: AppLanguage, url: URL? = nil) {
        self.language = language
        file = ProgressFile(url: url ?? ProgressFile<SavedState>.url(for: .parsers, language: language))
        state = file.load() ?? SavedState()
    }

    /// Troca de arquivo na troca de idioma, gravando antes o que estava pendente no anterior.
    func switchLanguage(to newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        language = newLanguage
        file.move(to: ProgressFile<SavedState>.url(for: .parsers, language: newLanguage))
        state = file.load() ?? SavedState()
    }

    func flush() { file.flush() }

    func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    var autoRun: Bool {
        get { state.autoRun }
        set { state.autoRun = newValue; scheduleSave() }
    }

    /// Saves the active screen to reopen there and feed the Overview recents list.
    func visit(_ route: Route, at date: Date = .now) {
        state.lastRoute = route.key
        if route != .overview {
            state.recent.removeAll { $0.route == route.key }
            state.recent.insert(SavedState.Visit(route: route.key, at: date), at: 0)
            if state.recent.count > 6 { state.recent.removeLast(state.recent.count - 6) }
        }
        scheduleSave()
    }

    /// The calc.gram text; restoring the default stores nil.
    var grammar: String {
        get { state.grammar ?? CalcGrammar.source(for: language) }
        set { state.grammar = newValue == CalcGrammar.source(for: language) ? nil : newValue; scheduleSave() }
    }

    func markVisited(_ chapter: String) {
        guard !state.visitedChapters.contains(chapter) else { return }
        state.visitedChapters.insert(chapter)
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() { file.save(state) }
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
    let bench: BenchModel
    /// Confirmation prompt to reset progress, triggered from the app menu or sidebar footer.
    var confirmingReset = false
    private var sessions: [String: ExerciseSession] = [:]

    init(language: AppLanguage) throws {
        self.language = language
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
        progress = ProgressStore(language: language)
        bench = BenchModel(language: language)
    }

    func t(_ en: String, _ pt: String) -> String {
        language.t(en, pt)
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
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

    /// Resets the current language's progress to first-launch state.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        progress.resetAll()
    }

    /// Analysis of the current calc.gram, or its syntax error.
    var grammarAnalysis: Result<GrammarAnalysis, any Error> {
        Result { try GrammarAnalysis(source: progress.grammar, language: language) }
    }

    /// "5 rules · 2 warnings", for the sidebar and Grammar screen.
    var grammarSummary: String {
        guard case .success(let a) = grammarAnalysis else { return t("syntax error", "erro de sintaxe") }
        let problems = a.leftRecursive.count + a.undefined.count + a.unreachable.count
        let rules = a.rules.count == 1 ? t("1 rule", "1 regra") : t("\(a.rules.count) rules", "\(a.rules.count) regras")
        if problems == 0 {
            return rules + t(" · no issues", " · nada a corrigir")
        }
        let warn = problems == 1 ? t("1 warning", "1 aviso") : t("\(problems) warnings", "\(problems) avisos")
        return rules + " · " + warn
    }

    /// Screen title and section for the navigation bar and recents list.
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

    /// Fraction of solved exercises and visited chapters.
    var overallProgress: Double {
        let solved = book.exercises.filter { progress.progress($0.id).solved }.count
        let chapters = progress.state.visitedChapters.count
        let total = book.exercises.count + Catalog.chapterCount
        return total == 0 ? 0 : Double(solved + min(chapters, Catalog.chapterCount)) / Double(total)
    }
}
