import LearnCore
import LearnUI
import Observation
import SwiftUI

/// The whole app: the language, the open course and the courses already opened in this run. A
/// course is only loaded when the learner enters it, and stays loaded until the app quits: going
/// back to it doesn't lose the screen, the code in the editor or the test results.
@MainActor
@Observable
final class Library {
    private(set) var language: AppLanguage {
        didSet { AppLanguage.current = language }
    }
    /// The launch language, which the system menus keep until the app reopens.
    let menuLanguage: AppLanguage
    /// The course in the window; `nil` is one of the app's pages (`page`).
    private(set) var current: CourseID?
    /// What the window shows when no course is open.
    private(set) var page: Page = .courses {
        didSet { UserDefaults.standard.set(page.rawValue, forKey: Self.lastPageKey) }
    }
    private(set) var summaries: [CourseID: CourseSummary] = [:]
    /// Each course's items in the language, with the titles the journal pages show.
    private(set) var catalogs: [CourseID: [StudyItem]] = [:]
    /// Each course's screens in the language, in course order, as the export lists them.
    private(set) var placeLists: [CourseID: [CoursePlace]] = [:] {
        didSet {
            places = placeLists.mapValues { list in Dictionary(list.map { ($0.route, $0) }, uniquingKeysWith: { first, _ in first }) }
        }
    }
    /// The same screens by route: the titles of the chapters read in the history and of the notes.
    private(set) var places: [CourseID: [String: CoursePlace]] = [:]
    /// The courses' study journal.
    let study: StudyLog
    /// What was studied on each day, for the streak and the History page.
    let history: StudyHistory
    /// The bookmarks and notes of the course screens.
    let notes: PageNotes
    /// The open screen's note popover, which the toolbar button and the Course menu open.
    var editingNote = false
    /// Help ▸ vim mode commands.
    var showsVimHelp = false
    /// The day's review in progress: the queue stays fixed while the learner answers.
    private(set) var review: ReviewSession?
    /// Where the learner has been, for the toolbar's Back and Forward; starts at the first screen opened.
    private var visits: VisitHistory<Place>?
    /// Global search (⌘K).
    let search = GlobalSearch()
    /// Explain for exercise errors, with the Mac's model.
    let explainer: ErrorExplainer
    /// The words of the search that opened a screen, marked on it until the learner leaves it.
    private(set) var highlight: SearchHighlight?
    @ObservationIgnored private var hosts: [CourseID: CourseHost] = [:]
    @ObservationIgnored private var decks: [CourseID: any ReviewDeck] = [:]
    @ObservationIgnored private var pendingRoute: String?
    @ObservationIgnored private let launch: LaunchOptions
    @ObservationIgnored private var refreshing: Task<Void, Never>?

    static let lastCourseKey = "lastCourse"
    static let lastPageKey = "lastPage"

    struct SearchHighlight: Equatable {
        let course: CourseID
        let route: String
        let terms: [String]
    }

    /// A screen of the window: an app page or a course screen.
    enum Place: Hashable {
        case page(Page)
        case screen(CourseID, route: String)
    }

    enum Page: String, Hashable {
        /// The Welcome screen, with all the courses.
        case courses
        case review
        case weakSpots
        case history
        case notes
    }

    init(launch: LaunchOptions, defaults: UserDefaults = .standard) {
        self.launch = launch
        explainer = ErrorExplainer.forLaunch(launch.explain)
        // With `-test` the course saves progress to a temporary file, and so does the journal.
        let studyURL = launch.test == nil ? StudyLog.defaultURL : LearnResources.temporary("study-log-\(UUID().uuidString).json")
        let historyURL = launch.test == nil ? StudyHistory.defaultURL : LearnResources.temporary("history-\(UUID().uuidString).json")
        history = StudyHistory(url: historyURL)
        notes = PageNotes(url: launch.test == nil ? PageNotes.defaultURL : LearnResources.temporary("notes-\(UUID().uuidString).json"))
        study = StudyLog(url: studyURL, seeders: Dictionary(uniqueKeysWithValues: Courses.all.map { ($0.id, $0.seed) }), history: history)
        let start = AppLanguage.resolve(launch: launch.language, defaults: defaults)
        language = start
        menuLanguage = start
        AppLanguage.current = language
        for course in CourseID.allCases {
            LearnResources.importLegacyProgress(for: course)
        }
        // `-route rust/chapter:ownership` opens a course on a screen; `-route library`, the Welcome
        // screen; `-route review`, the day's review; `-route weak`, the weak spots; `-route
        // history`, the history; `-route notes`, the bookmarks and notes. Without it, the last open
        // course or, if the app closed on one of its own pages, that page.
        if launch.route == "weak" {
            page = .weakSpots
        } else if launch.route == "history" {
            page = .history
        } else if launch.route == "notes" {
            page = .notes
        } else if launch.route == "review" {
            page = .review
        } else if let route = launch.route {
            let parts = route.split(separator: "/", maxSplits: 1).map(String.init)
            current = parts.first.flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            // The screen only applies to the route's course; `-route foo/bar` doesn't leave it for
            // the next one.
            pendingRoute = current != nil && parts.count > 1 ? parts[1] : nil
        } else {
            current = defaults.string(forKey: Self.lastCourseKey).flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            if current == nil { page = defaults.string(forKey: Self.lastPageKey).flatMap(Page.init(rawValue:)) ?? .courses }
        }
        search.setLanguage(language)
        if let query = launch.search {
            search.present()
            search.query = query
        }
        // After importing the standalone apps' progress, which the journal reads.
        Task { [study] in await study.seedIfNeeded() }
        // The screen titles (notes, history) also serve someone who opens straight into a course.
        refreshSummaries()
        search.notes = { [weak self] in self?.noteDocuments() ?? [] }
    }

    var host: CourseHost? { current.map(host(for:)) }

    func host(for course: CourseID) -> CourseHost {
        if let open = hosts[course] { return open }
        let route = pendingRoute
        pendingRoute = nil
        let host = Courses.entry(course).open(language, route, launch, CourseStudy(course: course, recorder: study))
        hosts[course] = host
        return host
    }

    func open(_ course: CourseID?) {
        search.dismiss()
        editingNote = false
        highlight = nil
        current = course
        if course == nil { page = .courses }
        UserDefaults.standard.set(course?.rawValue, forKey: Self.lastCourseKey)
    }

    func show(_ page: Page) {
        open(nil)
        self.page = page
        if page == .review { startReview() }
    }

    /// The screen in the window now.
    var place: Place {
        openPage.map { .screen($0.course, route: $0.route) } ?? .page(page)
    }

    /// The screen changed, by any path: the sidebar, a course link, the menu or search.
    func placeChanged() {
        guard visits != nil else {
            visits = VisitHistory(start: place)
            return
        }
        visits?.visit(place)
        search.dismiss()
        // Another screen's marking doesn't come back when the learner returns to it.
        if highlightTerms.isEmpty { highlight = nil }
    }

    /// ⌘[ and ⌘]. With the vim sheet open, the screen would change behind it.
    func step(_ direction: CourseSteps.Direction) {
        guard !showsVimHelp else { return }
        host?.step(direction, actions)
    }

    func goBack() { visits?.goBack().map(reopen) }
    func goForward() { visits?.goForward().map(reopen) }

    private func reopen(_ place: Place) {
        switch place {
        case .screen(let course, let route):
            open(course, route: route)
        case .page(let page):
            open(nil)
            self.page = page
            // Today's review comes back as it was, even on the final summary.
            if page == .review, review?.day != study.today { startReview() }
        }
    }

    private func title(_ place: Place) -> String {
        switch place {
        case .page(let page): page.title(language)
        case .screen(let course, let route):
            [course.title(language), self.place(course, route)?.title].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// Opens the course at the item, whether the course is open or not.
    func reveal(_ course: CourseID, item: String) {
        open(course)
        host(for: course).reveal(item: item)
    }

    /// The course screen open now, where the bookmark and the note live.
    var openPage: (course: CourseID, route: String)? {
        guard let host, let route = host.location else { return nil }
        return (host.course, route)
    }

    /// A screen's title in the language, from the catalog of places.
    func place(_ course: CourseID, _ route: String) -> CoursePlace? {
        places[course]?[route]
    }

    /// The notes with text, for search: the title and place are the screen's.
    private func noteDocuments() -> [(CourseID, [SearchDocument])] {
        let written = notes.all.filter(\.note.hasText)
        return Courses.ids.map { course in
            (course, written.filter { $0.course == course }.map { page in
                let place = place(course, page.route)
                return SearchDocument(kind: .note, title: place?.title ?? page.route, place: place?.place,
                                      text: page.note.text, target: SearchTarget(route: page.route))
            })
        }
    }

    /// Opens a course screen by route, as `-route` would, scrolled to section `section`.
    func open(_ course: CourseID, route: String, section: String? = nil) {
        open(course)
        let jump = section.map { id in self.section(course, route, id)?.jump ?? id }
        host(for: course).open(route: route, anchor: jump)
    }

    /// A bookmarked section, from the catalog of places; `nil` if the screen no longer has it.
    func section(_ course: CourseID, _ route: String, _ id: String) -> CourseSection? {
        place(course, route)?.sections.first { $0.id == id }
    }

    /// The bookmarked sections of the open screen, and how to bookmark another, for each section heading.
    var sectionMarks: SectionMarks? {
        guard let page = openPage else { return nil }
        let notes = notes
        return SectionMarks(marked: Set(notes.note(page.course, page.route)?.sections ?? [])) {
            notes.toggleSection($0, page.course, page.route)
        }
    }

    /// Opens the course at a search result's place and closes the panel.
    func open(_ hit: SearchHit) {
        open(hit.course)
        let target = hit.document.target
        host(for: hit.course).open(route: target.route, anchor: target.anchor)
        // What a note found is in the note, not on the page.
        if hit.document.kind != .note {
            highlight = SearchHighlight(course: hit.course, route: target.route, terms: hit.terms)
        }
    }

    /// The words to mark on the open screen: the search's, if it is the result's screen.
    var highlightTerms: [String] {
        guard let highlight, let page = openPage, page.course == highlight.course, page.route == highlight.route else { return [] }
        return highlight.terms
    }

    /// The courses' weak spots, from what the journal knows and the catalogs already read.
    var weakSpots: [WeakSpot] {
        WeakSpot.list(entries: study.entries, catalogs: Courses.ids.compactMap { id in catalogs[id].map { (id, $0) } })
    }

    /// What is left to review today, counted live from the journal.
    var reviewQueue: [ReviewRef] {
        StudySchedule.queue(entries: study.entries, catalogs: loadedCatalogs, today: study.today, allowed: [.inline, .redo])
    }

    var nextReview: (day: StudyDay, count: Int)? {
        StudySchedule.nextDue(entries: study.entries, catalogs: loadedCatalogs, after: study.today, allowed: [.inline, .redo])
    }

    private var loadedCatalogs: [(CourseID, [StudyItem])] {
        Courses.ids.compactMap { id in catalogs[id].map { (id, $0) } }
    }

    func item(_ ref: ReviewRef) -> StudyItem? {
        catalogs[ref.course]?.first { $0.id == ref.id }
    }

    func deck(_ course: CourseID) -> (any ReviewDeck)? {
        if let deck = decks[course] { return deck }
        let deck = Courses.entry(course).reviewDeck(language)
        decks[course] = deck
        return deck
    }

    /// Starts the day's review, unless one from today is still halfway. Items the course can no
    /// longer show (content that changed) are left out.
    func startReview() {
        if let review, !review.finished, review.day == study.today { return }
        restartReview()
    }

    /// A new review with what is still left today, such as the skipped items. The final summary
    /// also counts what was already answered today.
    func restartReview() {
        let refs = reviewQueue.filter {
            item($0)?.review == .redo || deck($0.course)?.options(item: $0.id).isEmpty == false
        }
        review = ReviewSession(day: study.today, items: refs, continuing: review)
    }

    func answerReview(_ choice: String) {
        guard let review, let ref = review.current, review.choice == nil, let deck = deck(ref.course) else { return }
        let outcome: ReviewOutcome = deck.isRight(item: ref.id, choice: choice) ? .right : .wrong
        review.answer(choice, outcome)
        study.review(ref, outcome)
    }

    /// Opens the exercise in the course, to redo from scratch. The course returns the result and
    /// the learner to the review.
    func redo(_ ref: ReviewRef) {
        let run = ReviewRun(item: ref.id, finish: { [weak self] outcome in
            self?.finishRedo(ref, outcome)
        }, back: { [weak self] in
            self?.show(.review)
        })
        open(ref.course)
        host(for: ref.course).review(item: ref.id, run: run)
    }

    private func finishRedo(_ ref: ReviewRef, _ outcome: ReviewOutcome) {
        study.review(ref, outcome)
        if let review, review.current == ref, review.choice == nil { review.answer(Self.redone, outcome) }
    }

    /// The "choice" of a redone exercise, which has no options.
    static let redone = "redone"

    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
        decks = [:]
        // The open explanation was written in the other language.
        explainer.close()
        search.setLanguage(next)
        next.save()
        hosts.values.forEach { $0.setLanguage(next) }
        refreshSummaries()
    }

    /// Counts the courses' progress off the main thread. Until the count arrives, the Welcome
    /// screen shows the previous one; a count made in the previous language is discarded. The count
    /// reads the files, so the open courses first write what is still waiting on the delay: an
    /// exercise solved just before going back to the Welcome screen already shows in the card.
    func refreshSummaries() {
        hosts.values.forEach { $0.saveProgress() }
        study.flush()
        notes.flush()
        refreshing?.cancel()
        let language = language
        refreshing = Task {
            async let next = Self.summaries(in: language)
            async let items = Self.catalogs(in: language)
            async let screens = Self.places(in: language)
            let (counted, listed, opened) = await (next, items, screens)
            guard !Task.isCancelled, language == self.language else { return }
            summaries = counted
            catalogs = listed
            placeLists = opened
            // With `-route review` the page opens before the catalogs, which say what to review.
            if page == .review, current == nil, review?.items.isEmpty != false { restartReview() }
        }
    }

    @concurrent
    nonisolated private static func catalogs(in language: AppLanguage) async -> [CourseID: [StudyItem]] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.items(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    @concurrent
    nonisolated private static func places(in language: AppLanguage) async -> [CourseID: [CoursePlace]] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.places(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    @concurrent
    nonisolated private static func summaries(in language: AppLanguage) async -> [CourseID: CourseSummary] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.summary(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    var actions: LibraryActions {
        LibraryActions(
            open: { [weak self] in self?.open($0) },
            back: visits?.previous.map { place in .init(title: title(place)) { [weak self] in self?.goBack() } },
            forward: visits?.next.map { place in .init(title: title(place)) { [weak self] in self?.goForward() } }
        )
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Before quitting, each open course saves progress and closes what it needs to (SQL's
    /// PostgreSQL).
    func prepareToQuit() async {
        for host in hosts.values {
            host.saveProgress()
            await host.prepareToQuit()
        }
        study.flush()
        notes.flush()
    }
}
