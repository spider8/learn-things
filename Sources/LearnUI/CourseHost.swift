import LearnCore
import SwiftUI

/// A course open inside the app: its model and the window it draws. Each interface module (TCPUI,
/// SQLUI…) has its own, and the app only talks to the courses through here.
@MainActor
public protocol CourseHost: AnyObject {
    var course: CourseID { get }
    /// A part of the app window (`CourseWindow`), drawn by this course.
    func view(of part: CoursePart) -> AnyView
    func setLanguage(_ language: AppLanguage)
    /// Opens the confirmation to reset this course's progress.
    func requestReset()
    /// Help menu links and shortcuts while the course is open.
    func helpItems() -> [HelpItem]
    /// Saves now the progress still waiting on `ProgressFile`'s delay. The app calls it before
    /// counting the Welcome screen summaries, which read the file, and before quitting. Cheap: with
    /// nothing waiting, writes nothing.
    func saveProgress()
    /// What to close before the app quits, after `saveProgress`: in SQL, PostgreSQL.
    func prepareToQuit() async
    /// Shows a course item (an exercise, a question, a checkpoint) by the id it has in the journal,
    /// whether the course is already open or not. An id the course doesn't know changes nothing.
    func reveal(item: String)
    /// Opens an exercise to redo from scratch in the day's review (`ReviewRun`), without touching
    /// the saved code. An id the course can't redo changes nothing.
    func review(item: String, run: ReviewRun)
    /// Opens a course screen as `-route` and `-anchor` would open it at launch: it is where a
    /// search result leads (`SearchTarget`). A route the course doesn't know changes nothing.
    func open(route: String, anchor: String?)
    /// The route of the screen open now, as in `-route`: where the bookmark and the note live.
    /// `nil` in a course that didn't open.
    var location: String? { get }
    /// Whether the course screens follow View ▸ Make Text Bigger (⌘+). All courses do; only the
    /// screen of a course that didn't open has no text to enlarge.
    var scalesText: Bool { get }
    /// The readings and exercises in sidebar order, and how to open one of them.
    var path: [CourseStep] { get }
    func open(step key: String)
    /// Whether ⌘[ and ⌘] go back and forward in history on a screen outside the path (the Overview, a lab).
    var stepsThroughHistory: Bool { get }
    /// The open screen's menu: the exercise, checkpoint, playground or chapter. `nil` on the
    /// others, where the menu is disabled and ⌘↩ passes on, to the screen's editor or button.
    /// Previous and Next don't go in here: the app puts them at its end, on any screen.
    var screenMenu: MenuContent? { get }
    /// The course's own menus (Parsers' Navigate, TCP's Network, SQL's Navigate and Database). At
    /// most two.
    func courseMenus(_ library: LibraryActions) -> [MenuContent]
}

public extension CourseHost {
    var scalesText: Bool { true }
    func courseMenus(_ library: LibraryActions) -> [MenuContent] { [] }
    func prepareToQuit() async {}
    var stepsThroughHistory: Bool { false }

    /// ⌘[ and ⌘]: the neighbor of the screen open at this moment. Without a neighbor, nothing happens.
    func step(_ direction: CourseSteps.Direction, _ library: LibraryActions) {
        if let steps = CourseSteps(path, at: location) {
            if let step = steps[direction] { open(step: step.key) }
        } else if stepsThroughHistory {
            (direction == .previous ? library.back : library.forward)?.go()
        }
    }
}

public struct HelpItem: Identifiable {
    public enum Action {
        case open(URL)
        case run(@MainActor () -> Void)
    }

    public let id = UUID()
    public let title: String
    public let action: Action
    /// A separator before this item.
    public let startsGroup: Bool

    public init(_ title: String, url: String, startsGroup: Bool = false) {
        self.title = title
        action = .open(URL(string: url)!)
        self.startsGroup = startsGroup
    }

    public init(_ title: String, startsGroup: Bool = false, run: @escaping @MainActor () -> Void) {
        self.title = title
        action = .run(run)
        self.startsGroup = startsGroup
    }
}

/// A course's items that are answered on the review screen (`StudyItem.Review.inline`), in one
/// language, without opening the course. The choice is kept by the review, not by the card:
/// switching language midway draws the same card in the other language, with the answer already
/// given.
@MainActor
public protocol ReviewDeck: AnyObject {
    /// The item's options, in the order the card shows them: keys 1 to 4 choose them.
    func options(item: String) -> [String]
    func isRight(item: String, choice: String) -> Bool
    /// The statement and the options; with `choice`, the right answer and the explanation.
    func card(item: String, choice: String?, choose: @escaping (String) -> Void) -> AnyView?
}

/// A course's progress as the app's Welcome screen shows it, read from disk without opening the course.
public struct CourseSummary: Sendable, Equatable {
    public var done: Int
    public var total: Int
    /// "exercises", "checkpoints"…, already in the language.
    public var unit: String
    /// The first item still unsolved, already in the language. It isn't where the course reopens:
    /// opening the course goes back to the last screen open in it.
    public var next: String?
    /// Whether the learner has already solved, tried or opened something besides the Overview
    /// (`ProgressTally.started`).
    public var started: Bool
    /// A second count, in the course that has two: in SQL, the chapter exercises beside the
    /// practice ones. The card shows it under the first; the course is only finished with both
    /// complete.
    public var secondary: Count?

    public struct Count: Sendable, Equatable {
        public var done: Int
        public var total: Int
        public var unit: String

        public init(done: Int, total: Int, unit: String) {
            self.done = done
            self.total = total
            self.unit = unit
        }
    }

    public init(done: Int, total: Int, unit: String, next: String? = nil) {
        self.done = done
        self.total = total
        self.unit = unit
        self.next = next
        started = done > 0
    }

    public init(_ tally: ProgressTally, unit: String, next: String?) {
        self.init(done: tally.done, total: tally.total, unit: unit, next: next)
        started = tally.started
    }

    public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
    public var finished: Bool {
        total > 0 && done == total && (secondary.map { $0.done == $0.total } ?? true)
    }
}

/// What each course module hands to the app: how to open the course and how to summarize progress.
///
/// `open` receives the language, the screen `-route` asked for in this course (`chapter:ownership`,
/// without the course prefix), the rest of the command line, read once by the app, and the study
/// journal as seen by the course. A course doesn't read `UserDefaults` looking for arguments: what
/// it needs from there goes into `LaunchOptions`.
///
/// The summary runs off the main thread, with the courses at the same time: it reads only what the
/// card shows (the ids, the next one's title and the progress file), never the whole course.
/// `seed`, `items`, `search` and `places` also run off it: what the progress in both languages has
/// for the journal (`StudySeed.read`), the course items in the language, with the title and how
/// they come back in review, what global search looks for in the course, and the screens it opens
/// by route.
public struct CourseEntry: Sendable {
    public typealias Open = @MainActor (_ language: AppLanguage, _ route: String?, _ launch: LaunchOptions, _ study: CourseStudy) -> CourseHost

    public let id: CourseID
    public let open: Open
    public let summary: @Sendable (_ language: AppLanguage) -> CourseSummary
    public let seed: StudyLog.Seeder
    public let items: @Sendable (_ language: AppLanguage) -> [StudyItem]
    /// The review cards, in courses that have items answered there.
    public let reviewDeck: @MainActor (_ language: AppLanguage) -> (any ReviewDeck)?
    public let search: @Sendable (_ language: AppLanguage) -> [SearchDocument]
    /// Every screen the course opens by route, with its title in the language.
    public let places: @Sendable (_ language: AppLanguage) -> [CoursePlace]

    public init(
        id: CourseID,
        open: @escaping Open,
        summary: @escaping @Sendable (AppLanguage) -> CourseSummary,
        seed: @escaping StudyLog.Seeder,
        items: @escaping @Sendable (AppLanguage) -> [StudyItem],
        reviewDeck: @escaping @MainActor (AppLanguage) -> (any ReviewDeck)? = { _ in nil },
        search: @escaping @Sendable (AppLanguage) -> [SearchDocument],
        places: @escaping @Sendable (AppLanguage) -> [CoursePlace]
    ) {
        self.id = id
        self.open = open
        self.summary = summary
        self.seed = seed
        self.items = items
        self.reviewDeck = reviewDeck
        self.search = search
        self.places = places
    }
}
