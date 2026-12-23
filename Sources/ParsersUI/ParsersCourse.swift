import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// O curso de Parsers dentro do Learn Things.
public enum ParsersCourse {
    public static let entry = CourseEntry(id: .parsers, open: { language, route, launch, study in
        UnavailableCourseHost.open(.parsers, language: language) { try ParsersHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { StudySeed.read(.parsers, under: "exercises") }, items: items(_:),
       search: ParsersSearch.documents(_:), places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let dir = ResourceLocator.directory(for: language)
        let chapters = ((try? Guide.load(from: dir))?.chapters ?? []).map { chapter in
            CoursePlace(route: Route.chapter(chapter.id).key, title: chapter.title,
                        sections: chapter.headings.map { CourseSection(id: $0.anchor, title: $0.text) })
        }
        let exercises = ((try? ExerciseBook.items(from: dir)) ?? []).map {
            CoursePlace(route: Route.exercise($0.id).key, title: $0.title, place: language.t("Exercises", "Exercícios"))
        }
        let tools = [
            CoursePlace(route: Route.grammar.key, title: language.t("Grammar", "Gramática")),
            CoursePlace(route: Route.bench.key, title: language.t("Parsing Bench", "Bancada de parsing")),
            CoursePlace(route: Route.library.key, title: language.t("Scanner Library", "Biblioteca do Scanner")),
        ]
        return [CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral"))] + chapters + exercises + tools
    }

    static func items(_ language: AppLanguage) -> [StudyItem] {
        let items = (try? ExerciseBook.items(from: ResourceLocator.directory(for: language))) ?? []
        return items.map { StudyItem(id: $0.id, title: $0.title, review: .redo) }
    }

    /// Exercícios resolvidos; o progresso da barra lateral também conta os capítulos lidos.
    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        guard let items = try? ExerciseBook.items(from: ResourceLocator.directory(for: language)) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let progress = ProgressFile<SavedState>.url(for: .parsers, language: language)
        let tally = ProgressTally(items: items.map(\.id), progressFile: progress, under: "exercises")
        return CourseSummary(tally, unit: unit, next: items.first { $0.id == tally.next }?.title)
    }
}

@MainActor
final class ParsersHost: CourseHost {
    let course = CourseID.parsers
    let app: CourseModel
    let navigator: Navigator

    init(language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        app = try CourseModel(language: language, launch: launch, study: study)
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        navigator = Navigator(start: route.flatMap(Route.init(key:)) ?? saved ?? .overview)
        // `-anchor demo-lr` (um diagrama) ou `-anchor conflitos` (uma seção) rola o capítulo ou a
        // biblioteca aberta por `-route` até lá.
        navigator.anchor = launch.anchor
        if let test = launch.test { app.runAtLaunch(test, on: navigator.route) }
    }

    func makeRoot() -> AnyView { AnyView(ParsersRoot(app: app, navigator: navigator)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.book.exercises.contains(where: { $0.id == item }) else { return }
        navigator.go(.exercise(item))
    }

    var location: String? { navigator.route.key }

    func open(route: String, anchor: String?) {
        guard let next = Route(key: route) else { return }
        switch next {
        case .chapter(let id) where app.guide.chapter(id: id) == nil: return
        case .exercise(let id) where app.book.exercise(id: id) == nil: return
        default: navigator.go(next, anchor: anchor)
        }
    }

    func review(item: String, run: ReviewRun) {
        guard let exercise = app.book.exercise(id: item) else { return }
        app.session(for: exercise).beginReview(run)
        navigator.go(.exercise(item))
    }

    func helpItems() -> [HelpItem] {
        let firstChapter = Catalog.chapters(for: app.language)[0]
        return [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [navigator] in navigator.go(.overview) },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + firstChapter.title) { [navigator] in navigator.go(firstChapter.route) },
            HelpItem(app.t("Glossary", "Glossário")) { [navigator] in navigator.go(.chapter("glossario")) },
        ]
    }
}

/// O curso com o que as telas dele leem do ambiente, e o menu Navegar enquanto ele está aberto.
private struct ParsersRoot: View {
    @Environment(\.library) private var library
    let app: CourseModel
    let navigator: Navigator

    var body: some View {
        ContentView()
            .environment(navigator)
            .environment(app)
            .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
            .focusedSceneValue(\.courseMenus, [navigateMenu])
    }

    /// Voltar e avançar nas telas do app, e as quatro telas fixas do curso. Num exercício, ⌘[ e ⌘] são
    /// do anterior e do próximo, como nos outros cursos.
    private var navigateMenu: MenuContent {
        let inExercise = if case .exercise = navigator.route { true } else { false }
        return MenuContent(title: app.t("Navigate", "Navegar"), items: [
            .init(app.t("Back", "Voltar"), shortcut: inExercise ? nil : .previous, enabled: library.back != nil) { library.back?.go() },
            .init(app.t("Forward", "Avançar"), shortcut: inExercise ? nil : .next, enabled: library.forward != nil) { library.forward?.go() },
            .init(app.t("Overview", "Visão geral"), shortcut: KeyboardShortcut("1", modifiers: .command), startsGroup: true) { navigator.go(.overview) },
            .init(app.t("Grammar", "Gramática"), shortcut: KeyboardShortcut("2", modifiers: .command)) { navigator.go(.grammar) },
            .init(app.t("Parsing Bench", "Bancada de parsing"), shortcut: KeyboardShortcut("3", modifiers: .command)) { navigator.go(.bench) },
            .init(app.t("Scanner Library", "Biblioteca do Scanner"), shortcut: KeyboardShortcut("4", modifiers: .command)) { navigator.go(.library) },
        ])
    }
}

extension ExerciseSession {
    /// O menu Exercício enquanto este exercício está aberto. Fora dele o ⌘↩ passa para o
    /// Analisar da bancada.
    func menu(_ app: CourseModel, _ navigator: Navigator) -> MenuContent {
        let prev = app.book.previous(before: exercise.id), next = app.book.next(after: exercise.id)
        return MenuContent(title: app.t("Exercise", "Exercício"), items: [
            .init(app.t("Test", "Testar"), shortcut: .run) { self.runTests() },
            .init(app.t("Show a Hint", "Mostrar uma dica"), enabled: hintsShown < exercise.hints.count, startsGroup: true) { self.showNextHint() },
            .init(app.t("View Solution…", "Ver a solução…")) { self.requestSolution() },
            .init(app.t("Reset to Starter Code", "Recomeçar do código inicial"), enabled: code != exercise.starter, startsGroup: true) { self.resetToStarter() },
            .init(app.t("Previous Exercise", "Exercício anterior"), shortcut: .previous, enabled: prev != nil, startsGroup: true) {
                if let prev { navigator.go(.exercise(prev.id)) }
            },
            .init(app.t("Next Exercise", "Próximo exercício"), shortcut: .next, enabled: next != nil) {
                if let next { navigator.go(.exercise(next.id)) }
            },
        ])
    }
}
