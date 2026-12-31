import LearnCore
import Observation

/// A day's review: the queue taken when it started and what the learner answered.
@MainActor
@Observable
final class ReviewSession {
    let day: StudyDay
    let items: [ReviewRef]
    private(set) var index = 0
    /// The answer to the item on display, until moving to the next.
    private(set) var choice: String?
    /// The day's answers, including those of a review from today that this one continues.
    private(set) var outcomes: [(ref: ReviewRef, outcome: ReviewOutcome)]
    /// The ones the learner left for later: they stay in today's review.
    private(set) var skipped = 0

    init(day: StudyDay, items: [ReviewRef], continuing earlier: ReviewSession? = nil) {
        self.day = day
        self.items = items
        outcomes = earlier.flatMap { $0.day == day ? $0.outcomes : nil } ?? []
    }

    var current: ReviewRef? { index < items.count ? items[index] : nil }
    var finished: Bool { index >= items.count }
    /// The right ones, with or without hints.
    var rightCount: Int { outcomes.count { $0.outcome != .wrong } }
    var missed: [ReviewRef] { outcomes.filter { $0.outcome == .wrong }.map(\.ref) }

    func answer(_ choice: String, _ outcome: ReviewOutcome) {
        self.choice = choice
        outcomes.append((current!, outcome))
    }

    func advance() {
        guard choice != nil else { return }
        index += 1
        choice = nil
    }

    func skip() {
        guard choice == nil, !finished else { return }
        skipped += 1
        index += 1
    }
}
