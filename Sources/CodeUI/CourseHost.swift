import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// A programming course inside Learn Things: the common screens with what the course declares.
package enum CodeCourse {
    package static func entry(_ id: CourseID, spec: @escaping @MainActor @Sendable () -> CourseSpec) -> CourseEntry {
        CourseEntry(id: id, open: { language, route, launch, study in
            UnavailableCourseHost.open(id, language: language) { try CodeHost(spec: spec(), language: language, route: route, launch: launch, study: study) }
        }, summary: { summary(id, $0) }, seed: { StudySeed.read(id, under: "exercises") }, items: { language in
            (try? Course.studyItems(from: LearnResources.directory(for: id), language: language)) ?? []
        }, reviewDeck: { PredictionDeck(spec: spec(), language: $0) }, search: { language in
            (try? Course.searchDocuments(from: LearnResources.directory(for: id), language: language)) ?? []
        }, places: { places(id, $0) })
    }

    static func places(_ course: CourseID, _ language: AppLanguage) -> [CoursePlace] {
        let fixed = [
            CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral")),
            CoursePlace(route: Route.playground.key, title: language.t("Playground", "Rascunho")),
        ]
        return fixed + ((try? Course.places(from: LearnResources.directory(for: course), language: language)) ?? [])
    }

    /// Reads the chapter index and, from the next exercise, only the title.
    static func summary(_ course: CourseID, _ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        let resources = LearnResources.directory(for: course)
        guard let ids = try? Course.exerciseIDs(from: resources, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let tally = ProgressTally(items: ids, progressFile: ProgressStore.defaultURL(for: course, language: language), under: "exercises")
        let next = tally.next.flatMap { try? Course.exerciseTitle($0, from: resources, language: language) }
        return CourseSummary(tally, unit: unit, next: next)
    }
}

@MainActor
final class CodeHost: CourseHost {
    let course: CourseID
    let app: CourseModel

    init(spec: CourseSpec, language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        course = spec.id
        app = try CourseModel(spec: spec, language: language, route: route, launch: launch, study: study)
    }

    func view(of part: CoursePart) -> AnyView { AnyView(CodeRoot(app: app, part: part)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.course.exercises.contains(where: { $0.id == item }) else { return }
        app.route = .exercise(item)
    }

    func review(item: String, run: ReviewRun) { app.review(item, run: run) }

    var location: String? { app.route.key }
    var path: [CourseStep] { app.path }
    func open(step key: String) { app.open(step: key) }

    var screenMenu: MenuContent? {
        switch app.route {
        case .overview: nil
        case .playground: app.playground.menu
        case .chapter: .chapter(app.language)
        case .exercise(let id): app.course.exercise(id: id).map { app.session($0).menu }
        }
    }

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .chapter(let id) where app.course.chapter(id: id) != nil:
            app.route = .chapter(id)
            app.readingJump = anchor
        case .exercise(let id) where app.course.exercise(id: id) != nil:
            app.route = .exercise(id)
        case .overview, .playground:
            app.route = Route(key: route)!
        default:
            break
        }
    }

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [app] in app.route = .overview },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.course.chapters.first?.title ?? "")) { [app] in
                if let first = app.course.chapters.first { app.route = .chapter(first.id) }
            },
            HelpItem(app.t("Playground", "Rascunho")) { [app] in app.route = .playground },
        ] + app.spec.helpLinks.enumerated().map { i, link in
            HelpItem(link.title(app.language), url: link.url, startsGroup: i == 0)
        }
    }
}

/// The course with what its screens read from the environment.
private struct CodeRoot: View {
    let app: CourseModel
    let part: CoursePart

    var body: some View {
        ContentView(part: part)
            .environment(app)
            .environment(\.codeLanguage, app.engine)
            .environment(\.courseFigures, app.spec.figures)
            .environment(\.joinsShortCode, app.spec.joinsShortCode)
    }
}

struct ContentView: View {
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    let part: CoursePart

    var body: some View {
        switch part {
        case .sidebar: Sidebar()
        case .screen:
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
                    Button(app.t("Reset", "Zerar"), role: .destructive) { app.resetProgress() }
                } message: {
                    Text(app.t(
                        "Deletes \(app.spec.resetWhat(.en)) you wrote in the exercises and the Playground, in English, and, in both languages, the passed tests, the hints you saw and the chapters you read. What you wrote in Portuguese stays. This cannot be undone.",
                        "Apaga \(app.spec.resetWhat(.pt)) que você escreveu nos exercícios e o Rascunho, em português, e, nos dois idiomas, os testes passados, as dicas vistas e os capítulos lidos. O que você escreveu em inglês fica. Não dá para desfazer.") + app.language.resetInAppPages)
                }
        case .inspector: inspector
        case .path(let width): breadcrumb(width)
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .playground: app.playground.screen
        case .chapter:
            if let chapter = app.currentChapter { ChapterView(chapter: chapter).id(chapter.id) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseView(session: app.session(exercise), showInspector: $showInspector).dropsSearchMarks(app.session(exercise)).id(exercise.id)
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .overview: OverviewInspector()
        case .playground: app.playground.inspector
        case .chapter:
            if let chapter = app.currentChapter { ChapterInspector(chapter: chapter).id(chapter.id) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseInspector(session: app.session(exercise)).dropsSearchMarks(app.session(exercise)).id(exercise.id)
            }
        }
    }

    private func breadcrumb(_ width: CGFloat) -> some View {
        let (section, title, counter): (String, String, String?) = switch app.route {
        case .overview:
            (app.spec.name, app.t("Overview", "Visão geral"), nil)
        case .playground:
            (app.t("Lab", "Laboratório"), app.t("Playground", "Rascunho"), nil)
        case .chapter:
            (app.currentChapter.map(app.shortName) ?? "",
             app.currentChapter?.title ?? "",
             app.currentChapter.map(app.chapterPosition))
        case .exercise:
            (app.currentChapter.map(app.shortName) ?? app.t("Exercises", "Exercícios"),
             app.currentExercise?.title ?? "",
             nil)
        }
        return PathBar(section: section, title: title, counter: counter, width: width, beside: buttons, key: app.route.key)
    }

    private var buttons: [ScreenButton] {
        switch app.route {
        case .overview: return []
        case .chapter: return [.icons(1)]
        case .playground: return app.playground.toolbarButtons
        case .exercise:
            guard let session = app.currentExercise.map(app.session) else { return [] }
            return session.exercise.kind == .predict
                ? [.named(app.t("Answer", "Responder"))]
                : [.icons(session.opensInPlayground ? 3 : 2), .named(app.t("Run Tests", "Testar"))]
        }
    }
}

struct Sidebar: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        // The footer sits below the list, not in a safeAreaInset: in a short window the last row of
        // the list showed under it.
        VStack(spacing: 0) {
            list
                .safeAreaBar(edge: .top, spacing: 4) { ToolchainHeader() }
                .scrollEdgeEffectStyle(.hard, for: .top)
            Divider().padding(.horizontal, 12)
            progress
        }
    }

    /// How many exercises have passed all the tests.
    private var progress: some View {
        let total = app.course.exercises.count
        let solved = app.solvedCount
        return SidebarProgress(
            value: Double(solved), total: Double(max(total, 1)),
            summary: app.language.exercises(solved, of: total)
        )
    }

    private var list: some View {
        ScrollViewReader { proxy in
            rows
                .sidebarAutoScroll(proxy: proxy, route: app.route)
        }
    }

    private var rows: some View {
        List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
            NavigationLink(value: Route.overview) {
                SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
            }
            .id(Route.overview)
            NavigationLink(value: Route.playground) {
                SidebarLabel(title: app.t("Playground", "Rascunho"), symbol: "square.and.pencil")
            }
            .id(Route.playground)
            ForEach(app.course.chapters) { chapter in
                SidebarGroup(Chapter.listName(chapter.part, number: chapter.number, title: chapter.title, language: app.language)) {
                    NavigationLink(value: Route.chapter(chapter.id)) {
                        Label {
                            HStack(spacing: 6) {
                                Text(chapter.part == .course ? app.t("Reading", "Leitura") : app.t("The guide", "O guia")).lineLimit(1)
                                Spacer(minLength: 4)
                                SidebarBookmark(route: Route.chapter(chapter.id).key)
                                if app.progress.isRead(chapter.id) {
                                    ReadMark()
                                }
                            }
                        } icon: {
                            Image(systemName: chapter.part == .course ? "book" : "text.magnifyingglass").whiteWhenSelected()
                        }
                        .whiteWhenSelected()
                    }
                    .id(Route.chapter(chapter.id))
                    ForEach(chapter.exercises) { exercise in
                        NavigationLink(value: Route.exercise(exercise.id)) {
                            ExerciseRow(exercise: exercise, progress: app.progress.progress(exercise.id))
                        }
                        .id(Route.exercise(exercise.id))
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }
}

private struct ExerciseRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var language
    let exercise: Exercise
    let progress: ExerciseProgress

    var body: some View {
        Label {
            HStack(spacing: 6) {
                Text(exercise.title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                SidebarBookmark(route: Route.exercise(exercise.id).key)
                if progress.solved {
                    Image(systemName: "checkmark.circle.fill")
                        .rowTint(Theme.pass)
                        .accessibilityLabel(lang.t("solved", "resolvido"))
                        .accessibilityRemoveTraits(.isSelected)
                } else if progress.total > 0 {
                    Text("\(progress.passed)/\(progress.total)")
                        .font(.subheadline.monospacedDigit())
                        .rowTint(Theme.secondary)
                }
            }
        } icon: {
            Image(systemName: exercise.kind.symbol)
                .rowTint(progress.solved ? Theme.pass : Theme.secondary)
        }
        .whiteWhenSelected()
        .help((language?.kindLabel(exercise.kind, in: lang) ?? "") + (progress.showsConcept ? ": " + exercise.concept : ""))
    }
}

/// The course and the tool in use, at the top of the sidebar.
private struct ToolchainHeader: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        CourseSwitcher(app.spec.id, subtitle: subtitle, warns: app.toolchainState.isMissing)
            .help(app.toolchainState.toolchain?.version ?? subtitle)
    }

    private var subtitle: String {
        switch app.toolchainState {
        case .searching: app.spec.searching(app.language)
        case .found(let toolchain): toolchain.summary(in: app.language)
        case .missing(let outdated): outdated.map { app.t("\($0.title): too old", "\($0.title): velho demais") } ?? app.spec.notFound(app.language)
        case .blocked(_, let prerequisite): prerequisite.status(app.language)
        }
    }
}
