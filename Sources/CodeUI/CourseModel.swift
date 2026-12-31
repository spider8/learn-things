import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// The screens of a programming course.
package enum Route: Hashable {
    /// The Overview. The key is still "welcome": it is the one stored in progress and the one for `-route`.
    case overview
    case playground
    case chapter(String)
    case exercise(String)

    /// How the screen is saved in progress and how it is requested with `-route`.
    var key: String {
        switch self {
        case .overview: "welcome"
        case .playground: "playground"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
        case "playground": self = .playground
        default:
            if key.hasPrefix("chapter:") {
                self = .chapter(String(key.dropFirst("chapter:".count)))
            } else if key.hasPrefix("exercise:") {
                self = .exercise(String(key.dropFirst("exercise:".count)))
            } else {
                return nil
            }
        }
    }
}

/// Whether the language's tool (`rustc`, `go`, `bash`) has been found yet.
package enum ToolchainState {
    case searching
    case found(any CodeToolchain)
    /// None, or only one older than the course accepts (`outdated`).
    case missing(outdated: (any CodeToolchain)?)
    /// Found the tool, but without `prerequisite` it runs nothing.
    case blocked(any CodeToolchain, Prerequisite)

    /// The tool ready to run code; never the `.blocked` one.
    package var toolchain: (any CodeToolchain)? {
        if case .found(let toolchain) = self { toolchain } else { nil }
    }

    /// There is nothing to run code with: the tool or what it needs is missing.
    package var isMissing: Bool {
        switch self {
        case .missing, .blocked: true
        case .searching, .found: false
        }
    }
}

/// What the whole course shares: the content, the tool, the progress, and the open screen.
@MainActor
@Observable
package final class CourseModel {
    package let spec: CourseSpec
    package private(set) var language: AppLanguage
    package private(set) var course: Course
    package let progress: ProgressStore
    /// The study journal: each course counts hints, opened solutions, hits, and misses.
    let study: CourseStudy
    package let playground: any CoursePlayground
    @ObservationIgnored private let resources: URL?
    @ObservationIgnored private let progressURL: (AppLanguage) -> URL

    package private(set) var toolchainState = ToolchainState.searching
    private(set) var lookingAgain = false
    /// When the last Look again finished without finding it.
    private(set) var stillMissingAt: Date?

    /// What is missing to run code, in one sentence; nil with the tool ready or still being searched for.
    package var missingTool: String? {
        switch toolchainState {
        case .searching, .found: nil
        case .missing(nil): spec.missing(language)
        case .missing: t("The installed \(spec.name) is too old", "O \(spec.name) instalado é velho demais")
        case .blocked(_, let prerequisite): prerequisite.title(language)
        }
    }
    /// Exists while there is a tool that works; without it, nothing runs.
    package private(set) var runner: (any CodeRunner)?

    /// The code of some chapter's block, as it came in the course.
    package func isChapterExample(_ code: String) -> Bool {
        course.chapters.contains { spec.language.examples(in: $0.text).contains { $0.editable == code } }
    }

    package var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// The heading chosen in a chapter's panel; the reading scrolls to it.
    var readingJump: String?

    /// The block that opens already in Stages (`-view stages`), as soon as there is something to run it with.
    var stagesAtLaunch: CodeExample?
    @ObservationIgnored private var pendingStages: CodeExample?
    /// The block whose stages just appeared at opening; the reading scrolls to it, because the
    /// section heading may be far above and leave the stages out of the window.
    var stagesJump: CodeExample?

    /// A request to confirm resetting progress, coming from the app's menu.
    var confirmingReset = false

    /// One session per exercise, so that the test results survive switching screens.
    @ObservationIgnored private var sessions: [String: ExerciseSession] = [:]
    @ObservationIgnored private let launch: LaunchOptions

    package var engine: any CodeLanguage { spec.language }

    init(spec: CourseSpec, language: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy, resources: URL? = nil) throws {
        let course: Course
        do {
            course = try spec.language.loadCourse(language, from: resources)
        } catch {
            throw CourseResourceError(resources ?? spec.language.format.resources, error)
        }
        self.spec = spec
        self.course = course
        self.language = language
        self.resources = resources
        self.launch = launch
        self.study = study
        // With `-test`, the same two files in another folder: a single one would hide what is lost
        // when switching languages.
        let folder = launch.test.map { _ in LearnResources.testProgressURL(for: spec.id).deletingPathExtension() }
        progressURL = { language in
            let url = ProgressStore.defaultURL(for: spec.id, language: language)
            return folder.map { $0.appendingPathComponent(url.lastPathComponent) } ?? url
        }
        progress = ProgressStore(url: progressURL(language), course: spec.id)
        playground = spec.makePlayground(progress, language)
        // `-route rust/playground` on the command line opens straight at a screen; otherwise, the
        // last one open.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .chapter(let id) where course.chapter(id: id) == nil: route = .overview
        case .exercise(let id) where course.exercise(id: id) == nil: route = .overview
        default: route = saved ?? .overview
        }
        // `-anchor <título>` opens the chapter already scrolled to that section.
        readingJump = launch.anchor
        playground.app = self
        if launch.view == "stages" { findLongestPipeline() }
        Task { await findToolchain() }
    }

    /// `-view stages`: the longest pipeline of the open chapter, and its section for the reading to
    /// scroll to.
    private func findLongestPipeline() {
        guard let chapter = currentChapter, let found = Self.longestPipeline(in: chapter.text, engine: engine) else { return }
        pendingStages = found.example
        readingJump = found.heading
    }

    /// The block that runs and ends in the pipeline with the most stages, with the heading of the
    /// section it is in. The chapters build a pipeline stage by stage, and the first block usually
    /// has only two.
    static func longestPipeline(in text: String, engine: any CodeLanguage) -> (example: CodeExample, heading: String?)? {
        var heading: String?
        var longest: (example: CodeExample, heading: String?)?
        for block in MarkdownText.blocks(text) {
            if case .heading(let text) = block { heading = text }
            guard case .code(let info, let body) = block else { continue }
            let example = engine.example(info: info, body: body)
            guard example.runnable, let stages = example.pipeline?.stages.count else { continue }
            if stages > longest?.example.pipeline?.stages.count ?? 0 { longest = (example, heading) }
        }
        return longest
    }

    /// Looks for the tool. `-toolchain missing` pretends it doesn't exist, to see the installation
    /// screens without uninstalling anything; each course can pretend other states
    /// (`spec.pretend`).
    package func findToolchain() async {
        var search = launch.toolchain == "missing"
            ? ToolchainSearch.missing(outdated: nil) : await engine.findToolchain()
        if case .found(let found) = search, let pretended = spec.pretend(found, launch) {
            search = pretended
        }
        switch search {
        case .found(let found):
            if let prerequisite = spec.prerequisite(found) {
                toolchainState = .blocked(found, prerequisite)
                runner = nil
            } else {
                toolchainState = .found(found)
                runner = found.runner(language: language)
            }
        case .missing(let outdated):
            toolchainState = .missing(outdated: outdated)
            runner = nil
        }
        if runner != nil, let pending = pendingStages {
            pendingStages = nil
            stagesAtLaunch = pending
        }
        if let test = launch.test {
            runAtLaunch(test)
        }
    }

    /// The Look again button. The previous state holds until the answer, so that the card with the
    /// button doesn't disappear, and the search lasts long enough to see that it happened.
    func lookAgain() async {
        guard !lookingAgain else { return }
        lookingAgain = true
        try? await Task.sleep(for: .milliseconds(500))
        await findToolchain()
        lookingAgain = false
        stillMissingAt = toolchainState.isMissing ? Date() : nil
    }

    /// `-test starter`, `-test solution`, or `-test <arquivo>`: in an exercise, runs the tests with
    /// that code (in a prediction, answers it); in the Playground, runs whatever is in the editor.
    /// Used to check the result screens without clicking.
    private func runAtLaunch(_ what: String) {
        switch route {
        case .exercise:
            guard let exercise = currentExercise else { return }
            let session = session(exercise)
            // In a prediction, `solution` answers the right option and `starter` the first wrong one.
            if let prediction = exercise.prediction {
                session.choice = what == "solution" ? prediction.answer : prediction.options.first { $0.id != prediction.answer }?.id
                session.answer()
                return
            }
            switch what {
            case "starter": session.code = exercise.starter
            case "solution": session.loadSolution()
            default: if let code = try? String(contentsOfFile: what, encoding: .utf8) { session.code = code }
            }
            session.runTests()
        case .playground:
            playground.runAtLaunch(what == "starter" || what == "solution" ? nil : try? String(contentsOfFile: what, encoding: .utf8))
        case .overview, .chapter:
            break
        }
    }

    package func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Switches language on the spot, without reopening: another course, another progress file (the
    /// learner's code is written over one language's starter file), the runner's messages, and the
    /// Playground. The open screen stays the same, because the ids are the same in both languages.
    func setLanguage(_ next: AppLanguage) {
        guard next != language, let nextCourse = try? engine.loadCourse(next, from: resources) else { return }
        let left = sessions
        left.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        // Whether it is a chapter example can only be known with the course in its language.
        let carriesWork = !playground.holdsOnlyAnExample
        language = next
        course = nextCourse
        progress.switchFile(to: progressURL(next))
        progress.lastRoute = route.key
        runner = toolchainState.toolchain?.runner(language: next)
        playground.reload(language: next, carriesWork: carriesWork)
        readingJump = nil
        for (id, old) in left where old.isUnfinished {
            if let exercise = course.exercise(id: id) { session(exercise).takeOver(from: old) }
        }
    }

    /// Puts the course back to its first-launch state. The open sessions go with it, otherwise the
    /// code they keep in memory would be saved again.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        playground.reset()
        progress.flush()
        study.progressWasReset()
    }

    /// Redoes a graded exercise in the day's review.
    func review(_ id: String, run: ReviewRun) {
        guard let exercise = course.exercise(id: id), exercise.kind != .predict else { return }
        session(exercise).beginReview(run)
        route = .exercise(id)
    }

    func session(_ exercise: Exercise) -> ExerciseSession {
        if let open = sessions[exercise.id] { return open }
        let session = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = session
        return session
    }

    var currentChapter: Chapter? {
        switch route {
        case .chapter(let id): course.chapter(id: id)
        case .exercise(let id): course.exercise(id: id).flatMap { course.chapter(id: $0.chapter) }
        default: nil
        }
    }

    var currentExercise: Exercise? {
        guard case .exercise(let id) = route else { return nil }
        return course.exercise(id: id)
    }

    /// The next exercise to do: the first one that hasn't passed everything yet.
    var nextExercise: Exercise? {
        course.exercises.first { !progress.progress($0.id).solved }
    }

    /// The chapter to read before the next exercise: an earlier one left unread, or its own.
    /// Whoever has already worked on the exercise stays on it.
    var nextReading: Chapter? {
        guard let next = nextExercise, progress.progress(next.id).code == nil,
              let end = course.chapters.firstIndex(where: { $0.id == next.chapter }) else { return nil }
        return course.chapters[...end].first { !progress.isRead($0.id) }
    }

    /// "Chapter 3 of 11" or "In-depth guide 2 of 8", at the top of the page and on the cards.
    func eyebrow(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("Chapter \(chapter.number) of \(course.lessons.count)", "Capítulo \(chapter.number) de \(course.lessons.count)")
        case .guide: t("Deep guide \(chapter.number) of \(course.guides.count)", "Guia a fundo \(chapter.number) de \(course.guides.count)")
        }
    }

    /// "Chapter 3" or "Guide 2", in the toolbar path and in the sidebar.
    func shortName(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("Chapter \(chapter.number)", "Capítulo \(chapter.number)")
        case .guide: t("Guide \(chapter.number)", "Guia \(chapter.number)")
        }
    }

    /// "3 of 11" or "2 of 8", for the discreet counter in the reading toolbar.
    func chapterPosition(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("\(chapter.number) of \(course.lessons.count)", "\(chapter.number) de \(course.lessons.count)")
        case .guide: t("\(chapter.number) of \(course.guides.count)", "\(chapter.number) de \(course.guides.count)")
        }
    }

    /// Readings and exercises in sidebar order.
    var path: [CourseStep] {
        course.chapters.flatMap { chapter in
            [CourseStep(key: Route.chapter(chapter.id).key, title: chapter.title)]
                + chapter.exercises.map { CourseStep(key: Route.exercise($0.id).key, title: $0.title) }
        }
    }

    var steps: CourseSteps? { CourseSteps(path, at: route.key) }

    func open(step key: String) { Route(key: key).map { route = $0 } }

    func previousChapter(before chapter: Chapter) -> Chapter? {
        let all = course.chapters
        guard let i = all.firstIndex(of: chapter), i > 0 else { return nil }
        return all[i - 1]
    }

    func nextChapter(after chapter: Chapter) -> Chapter? {
        let all = course.chapters
        guard let i = all.firstIndex(of: chapter), i + 1 < all.count else { return nil }
        return all[i + 1]
    }

    var solvedCount: Int {
        course.exercises.filter { progress.progress($0.id).solved }.count
    }

    func readCount(_ chapters: [Chapter]) -> Int { chapters.count { progress.isRead($0.id) } }

    func solvedCount(in chapter: Chapter) -> Int {
        chapter.exercises.filter { progress.progress($0.id).solved }.count
    }
}
