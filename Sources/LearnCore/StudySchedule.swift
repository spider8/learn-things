import Foundation

/// An item in the review queue.
public struct ReviewRef: Hashable, Sendable {
    public let course: CourseID
    public let id: String

    public init(course: CourseID, id: String) {
        self.course = course
        self.id = id
    }
}

/// How a review went.
public enum ReviewOutcome: Sendable {
    case right
    /// Got it right with help (an exercise redone with hints): stays on the same rung.
    case hard
    case wrong
}

/// The interval ladder and the day's queue. Pure functions, tested with fixed days.
public enum StudySchedule {
    /// Each rung's intervals, in days. After the last, the item comes back every `beyond`.
    public static let intervals = [1, 3, 7, 21, 60]
    public static let beyond = 120

    /// How many items a day's review has, at most.
    public static let dailyLimit = 15
    /// How many items that have never been through review (the ones from progress from before the
    /// journal) enter per day: without this, the first day would have all of them at once.
    public static let newPerDay = 5
    /// Exercises to redo take at most half the day, so review doesn't turn into a two-hour session.
    public static let redoLimit = 7

    public static func interval(at step: Int) -> Int {
        step < intervals.count ? intervals[step] : beyond
    }

    /// The item after a review done on `day`.
    public static func apply(_ outcome: ReviewOutcome, to entry: StudyEntry, on day: StudyDay) -> StudyEntry {
        var next = entry
        let step = entry.step ?? 0
        if entry.step == nil { next.introduced = day }
        switch outcome {
        case .right:
            next.step = step + 1
            next.streak += 1
        case .hard:
            next.step = step
            next.streak = 0
        case .wrong:
            next.step = 0
            next.streak = 0
            next.missed += 1
        }
        next.due = day.adding(days: interval(at: next.step!))
        next.lastReviewed = day
        return next
    }

    /// What is left of `today`'s review: first what is due, from the most overdue to the most
    /// recent; then, up to `newPerDay`, items that haven't been through review yet, weak spots
    /// first. What was already reviewed today comes out of the limits, so the queue doesn't refill
    /// on every answer. Only items from the catalogs whose review form is in `allowed` go in. The
    /// courses are interleaved.
    public static func queue(
        entries: [String: StudyEntry],
        catalogs: [(CourseID, [StudyItem])],
        today: StudyDay,
        allowed: Set<StudyItem.Review> = [.inline],
        limit: Int = dailyLimit,
        newLimit: Int = newPerDay,
        redoLimit: Int = redoLimit
    ) -> [ReviewRef] {
        struct Candidate {
            let ref: ReviewRef
            let entry: StudyEntry
            let redo: Bool
        }
        let candidates = catalogs.flatMap { course, items in
            items.compactMap { item -> Candidate? in
                guard allowed.contains(item.review), let entry = entries[StudyLog.key(course, item.id)] else { return nil }
                return Candidate(ref: ReviewRef(course: course, id: item.id), entry: entry, redo: item.review == .redo)
            }
        }
        let due = candidates
            .enumerated()
            .filter { $0.element.entry.step != nil && $0.element.entry.due.map { $0 <= today } == true }
            .sorted { ($0.element.entry.due!, $0.offset) < ($1.element.entry.due!, $1.offset) }
            .map(\.element)
        let fresh = candidates.filter { $0.entry.step == nil && ($0.entry.solved || $0.entry.missed > 0) }
        let freshOrdered = fresh.filter(\.entry.isWeak) + fresh.filter { !$0.entry.isWeak }

        let reviewed = candidates.filter { $0.entry.lastReviewed == today }
        let limit = limit - reviewed.count
        let newLimit = newLimit - candidates.count { $0.entry.introduced == today }
        var picked: [Candidate] = []
        var redos = reviewed.count(where: \.redo)
        func take(_ list: [Candidate], upTo cap: Int) {
            var taken = 0
            for candidate in list where picked.count < limit && taken < cap {
                if candidate.redo {
                    guard redos < redoLimit else { continue }
                    redos += 1
                }
                picked.append(candidate)
                taken += 1
            }
        }
        take(due, upTo: limit)
        take(freshOrdered, upTo: newLimit)
        return interleave(picked.map(\.ref))
    }

    /// Keeps the order, but avoids two items in a row from the same course while there is another.
    public static func interleave(_ refs: [ReviewRef]) -> [ReviewRef] {
        var rest = refs
        var out: [ReviewRef] = []
        while !rest.isEmpty {
            let index = rest.firstIndex { $0.course != out.last?.course } ?? 0
            out.append(rest.remove(at: index))
        }
        return out
    }

    /// When the next review after today is and how many items it has, for the empty screen.
    public static func nextDue(entries: [String: StudyEntry], catalogs: [(CourseID, [StudyItem])], after today: StudyDay,
                               allowed: Set<StudyItem.Review> = [.inline]) -> (day: StudyDay, count: Int)? {
        let days = catalogs.flatMap { course, items in
            items.compactMap { item -> StudyDay? in
                guard allowed.contains(item.review), let entry = entries[StudyLog.key(course, item.id)],
                      entry.step != nil, let due = entry.due, due > today else { return nil }
                return due
            }
        }
        guard let first = days.min() else { return nil }
        return (first, days.count { $0 == first })
    }
}
