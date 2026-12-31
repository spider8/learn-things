import AppKit
import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The SQL course inside Learn Things.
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

    /// The practice exercises, then the guide's exercises and questions in chapter order.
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

    /// The exercises with a grader and the guide's questions, from the single file for both
    /// languages. An exercise without a grader (`check: none`) marked as done doesn't count:
    /// there's no way to get it wrong. Only guide exercises mark `sawSolution` only before solving;
    /// in practice ones it counts like hints.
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

    /// Practice exercises solved and, as a second count, the chapter ones (solved or marked as
    /// done), the same two as the course sidebar. The next one is the first unsolved practice
    /// exercise.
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
    /// Starts the server when the screen appears. UI tests skip it.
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
        // A route to a chapter or exercise that no longer exists would open a blank screen.
        let navigator = Navigator(start: [requested, saved].compactMap { $0 }.first(where: app.has) ?? .overview, goReplacesAnchor: true)
        // `-anchor c01-3` (section) or `-anchor c01-e3` (example, exercise, question) scrolls the
        // chapter opened by `-route` to it.
        navigator.anchor = launch.anchor
        // `-scenario write-skew` opens the concurrency lab on that script; `free`, in free mode.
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

    /// A practice exercise opens on its own screen; a guide exercise or question (`c03-e2`,
    /// `c03-q1`) opens the chapter scrolled to it.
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

    /// ⌥⌘← and ⌥⌘→: chapter by chapter in the guide, exercise by exercise in the playground.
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

    /// The concurrency lab undoes what sessions A and B changed in loja, and the server stops.
    func prepareToQuit() async {
        await app.concurrencyLab.finish()
        await app.db.shutdown()
    }
}

