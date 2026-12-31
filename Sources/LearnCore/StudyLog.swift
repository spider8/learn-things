import Foundation
import Observation

/// A day of the local calendar, saved as `yyyy-MM-dd`. Review is decided by day: with a raw `Date`,
/// an item changed days when the time zone changed.
public struct StudyDay: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// The calculation is done in UTC, where every day has 24 hours.
    public func adding(days: Int) -> StudyDay {
        let utc = Self.utc
        let date = utc.date(from: DateComponents(year: year, month: month, day: day))!
        return StudyDay(utc.date(byAdding: .day, value: days, to: date)!, calendar: utc)
    }

    /// How many days are left until `other` (negative if it has passed).
    public func days(until other: StudyDay) -> Int {
        let utc = Self.utc
        let from = utc.date(from: DateComponents(year: year, month: month, day: day))!
        let to = utc.date(from: DateComponents(year: other.year, month: other.month, day: other.day))!
        return utc.dateComponents([.day], from: from, to: to).day!
    }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    public static func < (a: StudyDay, b: StudyDay) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "dia inválido: \(text)"))
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

/// The help the learner used on an item until the first success.
public enum StudyHelp: String, Codable, Sendable, Comparable {
    case none, hints, solution

    private var rank: Int {
        switch self {
        case .none: 0
        case .hints: 1
        case .solution: 2
        }
    }

    public static func < (a: StudyHelp, b: StudyHelp) -> Bool { a.rank < b.rank }
}

/// What the journal knows about an item: when it was solved, with how much help, how many times the
/// learner missed it and when it comes back in review.
public struct StudyEntry: Codable, Equatable, Sendable {
    public var solved = false
    /// `nil` in an item that came from progress from before the journal, which had no dates.
    public var firstSolved: Date?
    /// Came from progress from before the journal.
    public var seeded = false
    public var help: StudyHelp = .none
    /// Wrong answers: a prediction, a question, a review.
    public var missed = 0
    /// Consecutive successes in review. Two take the item off the weak spots.
    public var streak = 0
    /// The rung on the interval ladder; `nil` while the item isn't in the review queue.
    public var step: Int?
    public var due: StudyDay?
    public var lastReviewed: StudyDay?
    /// The day an item from progress from before the journal entered review: the queue only admits
    /// a few of these per day.
    public var introduced: StudyDay?

    public init() {}

    /// Solved with help, or answered wrong, and not yet answered right twice in a row in review.
    public var isWeak: Bool {
        ((solved && help != .none) || missed > 0) && streak < 2
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        firstSolved = try c.decodeIfPresent(Date.self, forKey: .firstSolved)
        seeded = try c.decodeIfPresent(Bool.self, forKey: .seeded) ?? false
        help = try c.decodeIfPresent(StudyHelp.self, forKey: .help) ?? .none
        missed = try c.decodeIfPresent(Int.self, forKey: .missed) ?? 0
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        step = try c.decodeIfPresent(Int.self, forKey: .step)
        due = try c.decodeIfPresent(StudyDay.self, forKey: .due)
        lastReviewed = try c.decodeIfPresent(StudyDay.self, forKey: .lastReviewed)
        introduced = try c.decodeIfPresent(StudyDay.self, forKey: .introduced)
    }
}

/// What a course reports to the journal.
public enum StudyEvent: Sendable {
    /// The learner opened a hint.
    case hint
    /// The learner opened the solution.
    case solution
    /// The tests passed, or the prediction or question was right. Repeating changes nothing.
    case solved
    /// The prediction or question was wrong.
    case missed
}

@MainActor
public protocol StudyRecorder: AnyObject {
    func record(_ event: StudyEvent, item: String, course: CourseID)
    /// A chapter or a reading was read to the end: it counts as study in the history. `route` is
    /// the screen's route, as in `-route` ("chapter:c20").
    func recordRead(route: String, course: CourseID)
    /// The course progress was reset and is already saved to disk.
    func courseWasReset(_ course: CourseID)
}

/// The journal seen from inside a course: the course reports what happened to an item of its own,
/// without knowing where or how that is kept.
@MainActor
public struct CourseStudy {
    public let course: CourseID
    /// Where each chapter's reading stopped.
    public let readingPlaces = ReadingPlaces()
    private let recorder: (any StudyRecorder)?

    public init(course: CourseID, recorder: (any StudyRecorder)?) {
        self.course = course
        self.recorder = recorder
    }

    /// A course that tells nobody anything.
    public static func none(_ course: CourseID) -> CourseStudy {
        CourseStudy(course: course, recorder: nil)
    }

    public func record(_ event: StudyEvent, _ item: String) {
        recorder?.record(event, item: item, course: course)
    }

    /// Call when the course marks a chapter or a reading as read, with the screen's route.
    public func read(_ route: String) {
        recorder?.recordRead(route: route, course: course)
    }

    /// Call after writing the reset progress to disk.
    public func progressWasReset() {
        readingPlaces.forget()
        recorder?.courseWasReset(course)
    }
}

/// The courses' study journal, in a single file for both languages (the ids are the same):
/// `Application Support/LearnThings/study-log.json`. Each course's progress is still its own; here
/// are the dates, the help used and the review schedule.
@MainActor
@Observable
public final class StudyLog: StudyRecorder {
    /// What each course already had in its progress, read from disk. Runs off the main thread.
    public typealias Seeder = @Sendable () -> [StudySeed]

    struct State: Codable {
        var entries: [String: StudyEntry] = [:]
        /// When the progress from before the journal was read. Only once.
        var seededAt: Date?

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            entries = try c.decodeIfPresent([String: StudyEntry].self, forKey: .entries) ?? [:]
            seededAt = try c.decodeIfPresent(Date.self, forKey: .seededAt)
        }
    }

    public private(set) var entries: [String: StudyEntry]
    @ObservationIgnored private var seededAt: Date?
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let seeders: [CourseID: Seeder]
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    /// What happens on each day, for the streak and the History page.
    public let history: StudyHistory?

    public init(url: URL, seeders: [CourseID: Seeder] = [:], history: StudyHistory? = nil, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        file = ProgressFile(url: url)
        let state = file.load() ?? State()
        entries = state.entries
        seededAt = state.seededAt
        self.seeders = seeders
        self.history = history
        self.now = now
        self.calendar = calendar
        history?.fillIfNeeded(from: entries)
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/study-log.json")
    }

    public var today: StudyDay { StudyDay(now(), calendar: calendar) }

    nonisolated public static func key(_ course: CourseID, _ id: String) -> String { "\(course.rawValue)/\(id)" }

    public func entry(_ course: CourseID, _ id: String) -> StudyEntry? { entries[Self.key(course, id)] }

    public func record(_ event: StudyEvent, item: String, course: CourseID) {
        let key = Self.key(course, item)
        var entry = entries[key] ?? StudyEntry()
        switch event {
        case .hint:
            if !entry.solved { entry.help = max(entry.help, .hints) }
        case .solution:
            if !entry.solved { entry.help = max(entry.help, .solution) }
        case .solved:
            guard !entry.solved else { return }
            entry.solved = true
            entry.firstSolved = now()
            if entry.step == nil { enqueue(&entry) }
            history?.record(.solved, key: key)
        case .missed:
            // A missed prediction or question goes into the queue even without being solved: it is
            // exactly what needs to come back.
            entry.missed += 1
            entry.streak = 0
            enqueue(&entry)
            history?.record(.missed, key: key)
        }
        guard entry != entries[key] else { return }
        entries[key] = entry
        save()
    }

    /// A review done today: the item goes up or back on the ladder (`StudySchedule.apply`).
    public func review(_ ref: ReviewRef, _ outcome: ReviewOutcome) {
        let key = Self.key(ref.course, ref.id)
        let entry = StudySchedule.apply(outcome, to: entries[key] ?? StudyEntry(), on: today)
        entries[key] = entry
        save()
        history?.record(.reviewed(outcome), key: key)
    }

    public func recordRead(route: String, course: CourseID) {
        history?.record(.read, key: Self.key(course, route))
    }

    public func courseWasReset(_ course: CourseID) {
        let prefix = course.rawValue + "/"
        entries = entries.filter { !$0.key.hasPrefix(prefix) }
        save()
        // The other language may still have what it had: it comes back as old progress.
        guard let seeder = seeders[course] else { return }
        Task {
            let seeds = await Self.run([course: seeder])
            for (course, list) in seeds { merge(list, into: course) }
        }
    }

    /// Reads, once, the progress the courses already had before the journal.
    public func seedIfNeeded() async {
        guard seededAt == nil else { return }
        let seeds = await Self.run(seeders)
        for (course, list) in seeds { merge(list, into: course) }
        seededAt = now()
        save()
    }

    /// What came from progress goes in alongside what the journal already has: what a course
    /// reported while the read was running isn't lost.
    func merge(_ seeds: [StudySeed], into course: CourseID) {
        var changed = false
        for seed in seeds {
            let key = Self.key(course, seed.id)
            var entry = entries[key] ?? StudyEntry()
            if seed.solved && !entry.solved {
                entry.solved = true
                entry.seeded = true
            }
            entry.help = max(entry.help, seed.help)
            entry.missed = max(entry.missed, seed.missed)
            guard entry != entries[key] else { continue }
            entries[key] = entry
            changed = true
        }
        if changed { save() }
    }

    public func flush() {
        file.flush()
        history?.flush()
    }

    /// An item enters (or goes back to) the first rung: tomorrow.
    private func enqueue(_ entry: inout StudyEntry) {
        entry.step = 0
        entry.due = today.adding(days: 1)
    }

    private func save() { file.save(State(entries: entries, seededAt: seededAt)) }

    @concurrent
    nonisolated private static func run(_ seeders: [CourseID: Seeder]) async -> [(CourseID, [StudySeed])] {
        await withTaskGroup { group in
            for (course, seeder) in seeders {
                group.addTask { (course, seeder()) }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }
}

private extension StudyLog.State {
    init(entries: [String: StudyEntry], seededAt: Date?) {
        self.init()
        self.entries = entries
        self.seededAt = seededAt
    }
}
