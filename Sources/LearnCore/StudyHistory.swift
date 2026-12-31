import Foundation
import Observation

/// What was studied in a day, by journal key (`StudyLog.key`): "rust/variaveis1",
/// "sql/chapter:c20". Each set keeps a key only once.
public struct StudyDayRecord: Codable, Equatable, Sendable {
    /// Exercises and checkpoints solved, questions and predictions answered right.
    public var solved: Set<String> = []
    /// Questions and predictions missed.
    public var missed: Set<String> = []
    /// Items answered or redone in the day's review.
    public var reviewed: Set<String> = []
    /// The reviewed ones that came back wrong.
    public var reviewMissed: Set<String> = []
    /// Chapters and readings read to the end, by route: "sql/chapter:c20".
    public var read: Set<String> = []

    public init() {}

    public var isEmpty: Bool { activityCount == 0 }

    /// How many things were done in the day: a question missed and then answered right counts once.
    public var activityCount: Int {
        solved.union(missed).count + reviewed.count + read.count
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        solved = try c.decodeIfPresent(Set<String>.self, forKey: .solved) ?? []
        missed = try c.decodeIfPresent(Set<String>.self, forKey: .missed) ?? []
        reviewed = try c.decodeIfPresent(Set<String>.self, forKey: .reviewed) ?? []
        reviewMissed = try c.decodeIfPresent(Set<String>.self, forKey: .reviewMissed) ?? []
        read = try c.decodeIfPresent(Set<String>.self, forKey: .read) ?? []
    }

    /// In order and without the empty sets, so the file doesn't change needlessly between saves.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        for (key, set) in [(CodingKeys.solved, solved), (.missed, missed), (.reviewed, reviewed), (.reviewMissed, reviewMissed), (.read, read)]
            where !set.isEmpty {
            try c.encode(set.sorted(), forKey: key)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case solved, missed, reviewed, reviewMissed, read
    }
}

/// What a course or the review report to the history.
public enum StudyActivity: Sendable {
    case solved, missed, read
    case reviewed(ReviewOutcome)
}

/// The streak of days studied. Pure functions, tested with fixed days.
public enum StudyStreak {
    /// Consecutive days with study ending today or yesterday: today without study doesn't break the
    /// streak yet.
    public static func current(_ days: Set<StudyDay>, today: StudyDay) -> Int {
        var day = days.contains(today) ? today : today.adding(days: -1)
        var count = 0
        while days.contains(day) {
            count += 1
            day = day.adding(days: -1)
        }
        return count
    }

    /// The longest run of consecutive days.
    public static func longest(_ days: Set<StudyDay>) -> Int {
        var best = 0
        var run = 0
        var previous: StudyDay?
        for day in days.sorted() {
            run = previous.map { $0.adding(days: 1) == day } == true ? run + 1 : 1
            best = max(best, run)
            previous = day
        }
        return best
    }
}

/// The courses' study history, day by day: `Application Support/LearnThings/history.json`, next to
/// the journal. The journal keeps each item's last state; here is what happened on each day, and
/// the streak comes from that. Resetting a course erases nothing here.
@MainActor
@Observable
public final class StudyHistory {
    struct State: Codable {
        var days: [String: StudyDayRecord] = [:]
        /// When the history was filled with the dates the journal already had. Only once.
        var filledAt: Date?

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            days = try c.decodeIfPresent([String: StudyDayRecord].self, forKey: .days) ?? [:]
            filledAt = try c.decodeIfPresent(Date.self, forKey: .filledAt)
        }
    }

    public private(set) var days: [StudyDay: StudyDayRecord]
    /// The chapters read on any day: reading again doesn't count again.
    @ObservationIgnored private var everRead: Set<String>
    @ObservationIgnored private var filledAt: Date?
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    public init(url: URL, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        file = ProgressFile(url: url)
        let state = file.load() ?? State()
        var days: [StudyDay: StudyDayRecord] = [:]
        for (text, record) in state.days {
            if let day = StudyDay(text) { days[day] = record }
        }
        self.days = days
        everRead = days.values.reduce(into: []) { $0.formUnion($1.read) }
        filledAt = state.filledAt
        self.now = now
        self.calendar = calendar
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/history.json")
    }

    public var today: StudyDay { StudyDay(now(), calendar: calendar) }

    /// A chapter counts the first time it is read to the end; the courses can always report it.
    public func record(_ activity: StudyActivity, key: String) {
        if case .read = activity {
            guard everRead.insert(key).inserted else { return }
        }
        let day = today
        var record = days[day] ?? StudyDayRecord()
        switch activity {
        case .solved: record.solved.insert(key)
        case .missed: record.missed.insert(key)
        case .read: record.read.insert(key)
        case .reviewed(let outcome):
            record.reviewed.insert(key)
            if outcome == .wrong { record.reviewMissed.insert(key) } else { record.reviewMissed.remove(key) }
        }
        guard record != days[day] else { return }
        days[day] = record
        save()
    }

    /// The first time, the days the journal already knows: when each item was last solved and
    /// reviewed. Progress from before the journal has no dates and is left out.
    public func fillIfNeeded(from entries: [String: StudyEntry]) {
        guard filledAt == nil else { return }
        for (key, entry) in entries {
            if let date = entry.firstSolved {
                days[StudyDay(date, calendar: calendar), default: StudyDayRecord()].solved.insert(key)
            }
            if let day = entry.lastReviewed {
                days[day, default: StudyDayRecord()].reviewed.insert(key)
            }
        }
        filledAt = now()
        save()
    }

    /// The days with some study.
    public var studiedDays: Set<StudyDay> { Set(days.filter { !$0.value.isEmpty }.keys) }

    public var currentStreak: Int { StudyStreak.current(studiedDays, today: today) }
    public var longestStreak: Int { StudyStreak.longest(studiedDays) }

    public func flush() { file.flush() }

    private func save() {
        var state = State()
        state.days = Dictionary(uniqueKeysWithValues: days.map { ($0.key.description, $0.value) })
        state.filledAt = filledAt
        file.save(state)
    }
}

extension StudyDay {
    /// `yyyy-MM-dd`, as the journal saves it.
    public init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }
}
