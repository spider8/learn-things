import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore
import SwiftUI

/// What the course loads once: guide, exercises, lab recordings and the database.
@MainActor
@Observable
final class CourseModel {
    private(set) var language: AppLanguage
    private(set) var guide: Guide
    private(set) var book: ExerciseBook
    private(set) var labs: [String: LabRecording]
    let info: DatabaseInfo
    private(set) var catalog: Catalog
    let db: DatabaseService
    private(set) var progress: ProgressStore
    /// The study journal: each course counts hints, opened solutions, hits, and misses.
    let study: CourseStudy
    /// `-test starter`, `-test solution`, `-test <file.sql>` or `-test <n>` on the command line.
    private let launchTest: String?
    /// State of the lab screens, shared between the screen and its side panel.
    let queryEditor: QueryEditorModel
    let planLab: PlanLab
    let concurrencyLab: ConcurrencyLab
    let schemaBrowser: SchemaBrowser
    /// Confirmation request to restore the store database, coming from the menu or the sidebar.
    var confirmingStoreReset = false
    /// Where the last restore of the store database stands, for the banner at the bottom of the window.
    private(set) var storeReset: StoreReset?
    /// A request to confirm resetting progress, coming from the app's menu.
    var confirmingProgressReset = false
    /// The exercise groups open in the sidebar. Switching courses rebuilds the sidebar, and in its
    /// `@State` they came back closed.
    var openModules: Set<Int> = [0]
    private var sessions: [String: ExerciseSession] = [:]

    /// `db`: an already open database, in tests that use the screens with their own server. The
    /// progress also belongs to the test alone.
    init(language lang: AppLanguage, launchTest: String?, study: CourseStudy, db ready: DatabaseService? = nil) throws {
        language = lang
        self.launchTest = launchTest
        self.study = study
        let content = try Content(lang)
        guide = content.guide
        book = content.book
        labs = content.labs
        let info: DatabaseInfo
        do {
            info = try DatabaseInfo.load(from: ResourceLocator.directory)
        } catch {
            throw CourseResourceError(ResourceLocator.directory, error)
        }
        self.info = info
        catalog = Catalog(guide: content.guide, language: lang)
        db = ready ?? DatabaseService(info: info, language: lang)
        progress = launchTest != nil || ready != nil
            ? ProgressStore(url: LearnResources.testProgressURL(for: .sql))
            : ProgressStore()
        queryEditor = QueryEditorModel(language: lang)
        planLab = PlanLab()
        concurrencyLab = ConcurrencyLab(language: lang, content: content.concurrency)
        schemaBrowser = SchemaBrowser()
    }

    /// What changes with the language: guide, exercises, lab recordings and the concurrency lab's
    /// text.
    private struct Content {
        let guide: Guide
        let book: ExerciseBook
        let labs: [String: LabRecording]
        let concurrency: ConcurrencyContent

        init(_ lang: AppLanguage) throws {
            let dir = ResourceLocator.content(lang)
            do {
                guide = try Guide.load(from: dir)
                book = try ExerciseBook.load(from: dir)
                labs = try LabRecording.loadAll(from: dir)
                concurrency = try ConcurrencyContent.load(from: dir)
            } catch {
                throw CourseResourceError(dir, error)
            }
        }
    }

    /// The chapter read: on reaching its end or through the ✓. It also counts toward the study
    /// history.
    func isRead(_ chapter: String) -> Bool { progress.state.visitedChapters.contains(chapter) }

    /// The chapters and the practice exercises, in sidebar order.
    var path: [CourseStep] {
        guide.ordered.map { CourseStep(key: Route.chapter($0.id).key, title: $0.title) }
            + book.exercises.map { CourseStep(key: Route.exercise($0.id).key, title: $0.title) }
    }

    func setChapterRead(_ id: String, _ read: Bool) {
        progress.setRead(id, read)
        if read { study.read(Route.chapter(id).key) }
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        // Without the content in the other language, the course stays in the current one, like the
        // other courses.
        guard newLanguage != language, let content = try? Content(newLanguage) else { return }
        ReaderRow.clearCache()
        BlockCache.clear()
        language = newLanguage
        guide = content.guide
        book = content.book
        labs = content.labs
        catalog = Catalog(guide: content.guide, language: newLanguage)
        for (id, session) in sessions {
            if let exercise = content.book.exercise(id: id) { session.setExercise(exercise) }
        }
        db.language = newLanguage
        queryEditor.setLanguage(newLanguage)
        concurrencyLab.setLanguage(newLanguage, content: content.concurrency)
    }

    /// With `-test`, the screen opened by `-route` already shows up in use as soon as the database
    /// starts, to check it without clicking: in an exercise, the tests run with that code; in the
    /// editor, the query (the file's, with `-test query.sql`) is executed, and `-test explain`
    /// measures it; in the plan, `-test query.sql` measures the file's; in the concurrency lab,
    /// `-test 4` advances four steps of the script; in the schema, `-test orders` shows the table's
    /// data, `-test c03`, the chapter's tables, and `-test diagram`, the diagram.
    func runLaunchTest(on route: Route) async {
        guard let launchTest else { return }
        switch route {
        case .exercise(let id):
            guard let exercise = book.exercise(id: id) else { return }
            let session = session(for: exercise)
            switch launchTest {
            case "starter": session.resetToStarter()
            case "solution": session.loadSolution()
            default:
                guard let code = try? String(contentsOfFile: launchTest, encoding: .utf8) else { return }
                session.code = code
            }
            session.runTests()
        case .editor:
            if let sql = try? String(contentsOfFile: launchTest, encoding: .utf8) { progress.editor = sql }
            let sql = progress.editor ?? QueryEditorModel.defaultText(for: language)
            if launchTest == "explain" { await queryEditor.explain(sql, db: db) } else { await queryEditor.execute(sql, db: db) }
        case .plan:
            guard let sql = try? String(contentsOfFile: launchTest, encoding: .utf8) else { return }
            progress.planQuery = sql
            await planLab.execute(sql, db: db, language: language)
        case .schema:
            if let tab = SchemaBrowser.Tab(rawValue: launchTest) {
                schemaBrowser.tab = tab
            } else if info.storeTables.contains(where: { $0.name == launchTest }) {
                schemaBrowser.show(SchemaBrowser.store)
                schemaBrowser.selection = launchTest
                // The first read discards the previous samples; the screen also asks for it.
                await schemaBrowser.load(db)
                await schemaBrowser.loadSample(launchTest, db)
            } else if info.setups[launchTest] != nil {
                schemaBrowser.show(launchTest)
            }
        case .concurrency:
            concurrencyLab.bind(db)
            // The database that just started resets the script on the screen's next update, and
            // would take the first step with it.
            try? await Task.sleep(for: .milliseconds(500))
            for _ in 0..<(Int(launchTest) ?? 0) {
                // A step only goes out when the previous one has answered or is waiting on a lock.
                for _ in 0..<40 where !concurrencyLab.canStep { try? await Task.sleep(for: .milliseconds(100)) }
                concurrencyLab.step()
            }
        default:
            break
        }
    }

    /// Returns the course to its first-launch state: exercise and example code, tests, hints,
    /// answers, read chapters, recents and the editor text. The open sessions go too, otherwise the
    /// code they hold in memory would be saved again. The store database doesn't change: for it
    /// there is "Reset the store Database…".
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        guideReview = nil
        queryEditor.clearHistory()
        progress.resetAll()
        progress.flush()
        study.progressWasReset()
    }

    /// The open exercise is always visible in the sidebar.
    func showModule(of route: Route) {
        if case .exercise(let id) = route, let exercise = book.exercise(id: id) { openModules.insert(exercise.module) }
    }

    enum StoreReset { case running, done }

    func resetStore() async {
        guard storeReset != .running else { return }
        storeReset = .running
        await db.resetStore()
        // A failure here is one of the whole server, and its banner reports it.
        guard db.isReady else { return storeReset = nil }
        queryEditor.clearOutput()
        concurrencyLab.reset(restore: false)
        storeReset = .done
        AccessibilityNotification.Announcement(language.t("The store database was reset.", "O banco store foi restaurado.")).post()
        try? await Task.sleep(for: .seconds(5))
        if storeReset == .done { storeReset = nil }
    }

    /// A guide exercise redone in the day's review. Its card stays in the chapter and keeps the
    /// state in the view itself, so the review's code lives here, apart from the progress.
    private(set) var guideReview: GuideReview?

    func beginGuideReview(_ exercise: GuideExercise, run: ReviewRun) {
        guideReview = GuideReview(run: run, code: exercise.starter)
    }

    func endGuideReview() { guideReview = nil }

    func session(for exercise: Exercise) -> ExerciseSession {
        if let s = sessions[exercise.id] { return s }
        let s = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = s
        return s
    }

    /// Chapters with their own setup run in their schema, with the store (public) behind.
    func searchPath(forChapter id: String) -> String {
        info.setups[id] != nil ? "\(id), public" : "public"
    }

    /// The chapters with their own tables, in guide order.
    var chaptersWithTables: [Chapter] { guide.chapters.filter { info.setups[$0.id] != nil } }

    func has(_ route: Route) -> Bool {
        switch route {
        case .chapter(let id): guide.chapter(id: id) != nil
        case .exercise(let id): book.exercise(id: id) != nil
        default: true
        }
    }

    /// Name of the screen and of the section it's in, for the navigation bar and the recents.
    func title(of route: Route) -> String {
        switch route {
        case .overview: language.t("Overview", "Visão geral")
        case .exercise(let id): book.exercise(id: id)?.title ?? ""
        case .chapter(let id): guide.chapter(id: id)?.title ?? ""
        default: catalog.item(for: route)?.item.title ?? ""
        }
    }

    func section(of route: Route) -> String? {
        let parts = sectionParts(of: route)
        return parts.isEmpty ? nil : parts.joined(separator: " › ")
    }

    /// Parts of the path to the screen, with no embedded separator, so the bar can draw the same
    /// chevron between all levels.
    func sectionParts(of route: Route) -> [String] {
        switch route {
        case .overview: []
        case .exercise(let id):
            book.exercise(id: id).map { [language.t("Exercises", "Exercícios"), book.modules[$0.module]] } ?? []
        default:
            catalog.item(for: route).map { [$0.section.title] } ?? []
        }
    }

    /// Practice exercises solved.
    var practiceTally: (done: Int, total: Int) {
        tally(book.exercises.map(\.id))
    }

    /// Exercises inside the chapters that are solved or, for manually checked ones, marked as done.
    var guideTally: (done: Int, total: Int) {
        tally(guide.chapters.flatMap { $0.exercises.map(\.id) })
    }

    private func tally(_ ids: [String]) -> (done: Int, total: Int) {
        (ids.filter { progress.progress($0).solved }.count, ids.count)
    }
}

@MainActor
@Observable
final class GuideReview {
    let run: ReviewRun
    var code: String
    var hintsShown = 0

    init(run: ReviewRun, code: String) {
        self.run = run
        self.code = code
    }
}
