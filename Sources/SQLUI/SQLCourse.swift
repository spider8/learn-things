import AppKit
import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O curso de SQL dentro do Learn Things.
public enum SQLCourse {
    public static let entry = CourseEntry(id: .sql, open: { language, route, launch, study in
        UnavailableCourseHost.open(.sql, language: language) { try SQLHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { seed(progressFile: ProgressStore.defaultURL) }, items: items(_:),
       reviewDeck: { SQLReviewDeck(language: $0) }, search: SQLSearch.documents(_:), places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let content = ResourceLocator.content(language)
        let overview = CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral"))
        let practice = ((try? ExerciseBook.items(from: content)) ?? []).map {
            CoursePlace(route: Route.exercise($0.id).key, title: $0.title, place: language.t("Practice", "Prática"))
        }
        guard let guide = try? Guide.load(from: content) else { return [overview] + practice }
        let catalog = Catalog(guide: guide, language: language)
        let chapters = guide.ordered.map { chapter in
            CoursePlace(route: Route.chapter(chapter.id).key, title: "\(chapter.num). \(chapter.title)",
                        sections: chapter.sections.map { CourseSection(id: $0.id, title: $0.title) })
        }
        let tools = catalog.tools.items.map { CoursePlace(route: $0.route.key, title: $0.title, place: catalog.tools.title) }
        return [overview] + chapters + practice + tools
    }

    /// Os exercícios da prática, e os exercícios e as perguntas do guia na ordem dos capítulos.
    static func items(_ language: AppLanguage) -> [StudyItem] {
        let content = ResourceLocator.content(language)
        let practice = ((try? ExerciseBook.items(from: content)) ?? []).map {
            StudyItem(id: $0.id, title: $0.title, place: language.t("Practice", "Prática"), review: .redo)
        }
        guard let guide = try? Guide.load(from: content) else { return practice }
        let chapters = guide.ordered.flatMap { chapter -> [StudyItem] in
            let place = "\(chapter.num). \(chapter.title)"
            let exercises = chapter.exercises.map {
                StudyItem(id: $0.id, title: $0.title, place: place, review: $0.check == .none ? .never : .redo)
            }
            let quizzes = chapter.quizzes.map {
                StudyItem(id: $0.id, title: RichText.plain($0.question), place: place, review: .inline)
            }
            return exercises + quizzes
        }
        return practice + chapters
    }

    /// Os exercícios com corretor e as perguntas do guia, do arquivo único dos dois idiomas. Um
    /// exercício sem corretor (`check: none`) marcado como feito não entra: não há como errar.
    /// Só os exercícios do guia marcam `sawSolution` apenas antes de resolver; nos da prática ele
    /// conta como dicas.
    static func seed(progressFile: URL) -> [StudySeed] {
        guard let guide = try? Guide.load(from: ResourceLocator.content(.pt)) else { return [] }
        let exercises = guide.chapters.flatMap(\.exercises)
        let guideIDs = Set(exercises.map(\.id))
        let ungraded = Set(exercises.filter { $0.check == .none }.map(\.id))
        let solved = StudySeed.read(files: [progressFile], under: "exercises", solutionIsHelp: guideIDs.contains)
            .filter { !ungraded.contains($0.id) }

        let root = (try? Data(contentsOf: progressFile))
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        let answers = root["quizzes"] as? [String: String] ?? [:]
        let quizzes = guide.chapters.flatMap(\.quizzes).compactMap { quiz -> StudySeed? in
            guard let answer = answers[quiz.id] else { return nil }
            let right = quiz.isRight(answer)
            return StudySeed(id: quiz.id, solved: right, missed: right ? 0 : 1)
        }
        return solved + quizzes
    }

    /// Exercícios da prática resolvidos e, numa segunda conta, os dos capítulos (resolvidos ou
    /// marcados como feitos), as mesmas duas da barra lateral do curso. O próximo é o primeiro da
    /// prática ainda não resolvido.
    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("practice exercises", "exercícios de prática")
        let content = ResourceLocator.content(language)
        guard let items = try? ExerciseBook.items(from: content) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let tally = ProgressTally(items: items.map(\.id), progressFile: ProgressStore.defaultURL, under: "exercises")
        var summary = CourseSummary(tally, unit: unit, next: items.first { $0.id == tally.next }?.title)
        if let guideIDs = try? Guide.exerciseIDs(from: content) {
            let guide = ProgressTally(items: guideIDs, progressFile: ProgressStore.defaultURL, under: "exercises")
            summary.secondary = .init(done: guide.done, total: guide.total, unit: language.t("guide exercises", "exercícios do guia"))
        }
        return summary
    }
}

@MainActor
final class SQLHost: CourseHost {
    let course = CourseID.sql
    let app: CourseModel
    let navigator: Navigator
    /// Liga o servidor quando a tela aparece. Os testes de tela dispensam.
    let startsServer: Bool

    init(app: CourseModel, navigator: Navigator, startsServer: Bool) {
        self.app = app
        self.navigator = navigator
        self.startsServer = startsServer
        navigator.follow { app.showModule(of: $0) }
    }

    convenience init(language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        let app = try CourseModel(language: language, launchTest: launch.test, study: study)
        let requested = route.flatMap(Route.init(key:))
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        // Uma rota para um capítulo ou exercício que não existe mais abriria uma tela em branco.
        let navigator = Navigator(start: [requested, saved].compactMap { $0 }.first(where: app.has) ?? .overview, goReplacesAnchor: true)
        // `-anchor c01-3` (seção) ou `-anchor c01-e3` (exemplo, exercício, pergunta) rola o capítulo
        // aberto por `-route` até lá.
        navigator.anchor = launch.anchor
        // `-scenario write-skew` abre o laboratório de concorrência nesse roteiro; `free`, no modo livre.
        let lab = app.concurrencyLab
        if launch.scenario == "free" { lab.mode = .free }
        if let scenario = lab.scenarios.first(where: { $0.id == launch.scenario }) { lab.scenario = scenario }
        self.init(app: app, navigator: navigator, startsServer: true)
    }

    func view(of part: CoursePart) -> AnyView {
        let view = ContentView(part: part).environment(navigator).environment(app)
        guard case .screen = part else { return AnyView(view) }
        return AnyView(view
            .task { [app, navigator, startsServer] in
                guard startsServer else { return }
                await app.db.ensureRunning()
                await app.runLaunchTest(on: navigator.route)
            }
            .onChange(of: navigator.route, initial: true) { [app] _, route in app.progress.visit(route) })
    }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func requestReset() { app.confirmingProgressReset = true }

    /// Um exercício da prática abre na tela dele; um exercício ou uma pergunta do guia (`c03-e2`,
    /// `c03-q1`) abre o capítulo rolado até ele.
    func reveal(item: String) {
        if app.book.exercises.contains(where: { $0.id == item }) {
            navigator.go(.exercise(item))
            return
        }
        let chapter = String(item.prefix { $0 != "-" })
        guard app.guide.chapter(id: chapter) != nil else { return }
        navigator.go(.chapter(chapter), anchor: item)
    }

    func review(item: String, run: ReviewRun) {
        if let exercise = app.book.exercises.first(where: { $0.id == item }) {
            app.session(for: exercise).beginReview(run)
            navigator.go(.exercise(item))
            return
        }
        let chapter = String(item.prefix { $0 != "-" })
        guard let exercise = app.guide.chapter(id: chapter)?.exercises.first(where: { $0.id == item }),
              exercise.check != .none else { return }
        app.beginGuideReview(exercise, run: run)
        navigator.go(.chapter(chapter), anchor: item)
    }
    func open(route: String, anchor: String?) {
        guard let next = Route(key: route), app.has(next) else { return }
        navigator.go(next, anchor: anchor)
    }

    var location: String? { navigator.route.key }
    var path: [CourseStep] { app.path }
    func open(step key: String) { navigator.open(step: key) }
    var stepsThroughHistory: Bool { true }

    var screenMenu: MenuContent? {
        switch navigator.route {
        case .exercise(let id):
            app.book.exercises.first { $0.id == id }.map { app.session(for: $0).menu(app) }
        case .chapter(let id) where app.guide.chapter(id: id) != nil:
            .chapter(app.language)
        default: nil
        }
    }

    func courseMenus(_ library: LibraryActions) -> [MenuContent] {
        [navigateMenu(app.language, library), databaseMenu(app.language)]
    }

    private func navigateMenu(_ lang: AppLanguage, _ library: LibraryActions) -> MenuContent {
        var items: [MenuContent.Item] = [
            .init(lang.t("Back", "Voltar"), enabled: library.back != nil) { library.back?.go() },
            .init(lang.t("Forward", "Avançar"), enabled: library.forward != nil) { library.forward?.go() },
            .init(lang.t("Previous", "Anterior"), shortcut: KeyboardShortcut(.leftArrow, modifiers: [.command, .option]),
                  enabled: neighbor(-1) != nil, startsGroup: true) { [self] in step(-1) },
            .init(lang.t("Next", "Próximo"), shortcut: KeyboardShortcut(.rightArrow, modifiers: [.command, .option]),
                  enabled: neighbor(1) != nil) { [self] in step(1) },
            .init(lang.t("Overview", "Visão geral"), startsGroup: true) { [navigator] in navigator.go(.overview) },
        ]
        items += app.catalog.tools.items.map { item in .init(item.title) { [navigator] in navigator.go(item.route) } }
        if case .chapter(let id) = navigator.route {
            let read = app.isRead(id)
            items.append(.init(read
                               ? lang.t("Mark Chapter as Unread", "Marcar o capítulo como não lido")
                               : lang.t("Mark Chapter as Read", "Marcar o capítulo como lido"),
                               shortcut: KeyboardShortcut("l", modifiers: [.command, .shift]), startsGroup: true) { [app] in
                app.setChapterRead(id, !read)
            })
        }
        return MenuContent(title: lang.t("Navigate", "Navegar"), items: items)
    }

    private func databaseMenu(_ lang: AppLanguage) -> MenuContent {
        var items: [MenuContent.Item] = [
            .init(lang.t("Reset the store Database…", "Restaurar o banco store…"), enabled: app.db.canReset) { [app] in app.confirmingStoreReset = true },
            .init(lang.t("Cancel Running Query", "Interromper a consulta"), shortcut: KeyboardShortcut(".", modifiers: .command),
                  enabled: app.db.busy > 0) { [app] in app.db.cancelRunning() },
        ]
        if case .failed = app.db.status {
            items.append(.init(lang.t("Retry Startup", "Tentar iniciar de novo"), startsGroup: true) { [app] in Task { await app.db.start() } })
        }
        return MenuContent(title: lang.t("Database", "Banco"), items: items)
    }

    /// ⌥⌘← e ⌥⌘→: capítulo a capítulo no guia, exercício a exercício no playground.
    private func step(_ delta: Int) {
        if let next = neighbor(delta) { navigator.go(next) }
    }

    private func neighbor(_ delta: Int) -> Route? {
        let exercises = app.book.exercises.map { Route.exercise($0.id) }
        let sequence = exercises.contains(navigator.route) ? exercises : app.catalog.sequence
        guard let i = sequence.firstIndex(of: navigator.route), sequence.indices.contains(i + delta) else { return nil }
        return sequence[i + delta]
    }

    func saveProgress() { app.progress.flush() }

    func helpItems() -> [HelpItem] {
        [HelpItem(app.language.t("Course Overview", "Visão geral do curso")) { [navigator] in navigator.go(.overview) }]
            + app.catalog.tools.items.map { item in HelpItem(item.title) { [navigator] in navigator.go(item.route) } }
    }

    /// O laboratório de concorrência desfaz o que as sessões A e B mudaram em loja, e o servidor
    /// para.
    func prepareToQuit() async {
        await app.concurrencyLab.finish()
        await app.db.shutdown()
    }
}

