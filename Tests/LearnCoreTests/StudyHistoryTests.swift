import Foundation
import Testing
@testable import LearnCore

@MainActor
struct StudyHistoryTests {
    final class Clock {
        var date: Date
        init(_ text: String) { date = ISO8601DateFormatter().date(from: text)! }
        func advance(days: Int) { date += Double(days) * 86_400 }
    }

    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func history(_ root: URL, clock: Clock) -> StudyHistory {
        StudyHistory(url: root.appendingPathComponent("history.json"), now: { clock.date }, calendar: Self.utc)
    }

    private func day(_ text: String) -> StudyDay { StudyDay(text)! }

    @Test func streakEndsTodayOrYesterday() {
        let days: Set = [day("2026-12-10"), day("2026-12-11"), day("2026-12-12"), day("2026-12-14")]
        #expect(StudyStreak.current(days, today: day("2026-12-14")) == 1)
        // Today still without study: yesterday's streak still counts.
        #expect(StudyStreak.current(days, today: day("2026-12-13")) == 3)
        #expect(StudyStreak.current(days, today: day("2026-12-16")) == 0)
        #expect(StudyStreak.current([], today: day("2026-12-16")) == 0)
        #expect(StudyStreak.longest(days) == 3)
        #expect(StudyStreak.longest([]) == 0)
    }

    @Test func streakCrossesMonthsAndYears() {
        let days: Set = [day("2026-12-30"), day("2026-12-31"), day("2027-01-01"), day("2027-01-02")]
        #expect(StudyStreak.current(days, today: day("2027-01-02")) == 4)
        #expect(StudyStreak.longest(days) == 4)
    }

    @Test func eachDayKeepsEachKeyOnce() throws {
        let root = try folder()
        let clock = Clock("2026-12-14T10:00:00Z")
        let history = history(root, clock: clock)
        history.record(.solved, key: "rust/variaveis1")
        history.record(.solved, key: "rust/variaveis1")
        history.record(.missed, key: "sql/c01-q1")
        history.record(.solved, key: "sql/c01-q1")
        history.record(.read, key: "sql/chapter:c20")
        history.record(.reviewed(.wrong), key: "go/canais")
        history.record(.reviewed(.right), key: "go/canais")
        let today = try #require(history.days[day("2026-12-14")])
        #expect(today.solved == ["rust/variaveis1", "sql/c01-q1"])
        #expect(today.missed == ["sql/c01-q1"])
        #expect(today.read == ["sql/chapter:c20"])
        // The last answer of the day counts.
        #expect(today.reviewed == ["go/canais"])
        #expect(today.reviewMissed.isEmpty)
        // A question missed and then answered right counts once.
        #expect(today.activityCount == 4)

        clock.advance(days: 1)
        history.record(.read, key: "tcp/reading:camadas")
        // Reading an already read chapter again doesn't count again, not even the next day.
        history.record(.read, key: "sql/chapter:c20")
        #expect(history.days[day("2026-12-15")]?.read == ["tcp/reading:camadas"])
        #expect(history.studiedDays == [day("2026-12-14"), day("2026-12-15")])
        #expect(history.currentStreak == 2)
    }

    @Test func daysSurviveAReloadInOrder() throws {
        let root = try folder()
        let clock = Clock("2026-12-14T10:00:00Z")
        let first = history(root, clock: clock)
        first.record(.solved, key: "rust/b")
        first.record(.solved, key: "rust/a")
        first.flush()
        let text = try String(contentsOf: root.appendingPathComponent("history.json"), encoding: .utf8)
        #expect(text.contains(#""2026-12-14":{"solved":["rust\/a","rust\/b"]}"#))
        #expect(!text.contains("missed"))
        first.record(.read, key: "go/chapter:canais")
        first.flush()
        let second = history(root, clock: clock)
        #expect(second.days[day("2026-12-14")]?.solved == ["rust/a", "rust/b"])
        clock.advance(days: 3)
        second.record(.read, key: "go/chapter:canais")
        #expect(second.days.count == 1)
    }

    @Test func fillsOnceFromTheDatesTheLogHas() throws {
        let root = try folder()
        let clock = Clock("2026-12-20T10:00:00Z")
        var solved = StudyEntry()
        solved.solved = true
        solved.firstSolved = ISO8601DateFormatter().date(from: "2026-12-15T23:30:00Z")
        solved.lastReviewed = day("2026-12-18")
        var seeded = StudyEntry()
        seeded.solved = true
        seeded.seeded = true
        let history = history(root, clock: clock)
        history.fillIfNeeded(from: ["rust/a": solved, "rust/old": seeded])
        #expect(history.days[day("2026-12-15")]?.solved == ["rust/a"])
        #expect(history.days[day("2026-12-18")]?.reviewed == ["rust/a"])
        #expect(history.days.count == 2)
        // A second time neither repeats nor undoes.
        history.record(.read, key: "sql/chapter:c01")
        history.fillIfNeeded(from: [:])
        #expect(history.days.count == 3)
        history.flush()
        let reloaded = self.history(root, clock: clock)
        reloaded.fillIfNeeded(from: ["rust/b": solved])
        #expect(reloaded.days[day("2026-12-15")]?.solved == ["rust/a"])
    }

    @Test func theLogForwardsFirstSolvesMissesReviewsAndReading() throws {
        let root = try folder()
        let clock = Clock("2026-12-14T10:00:00Z")
        let history = history(root, clock: clock)
        let log = StudyLog(url: root.appendingPathComponent("study-log.json"), history: history, now: { clock.date }, calendar: Self.utc)
        let rust = CourseStudy(course: .rust, recorder: log)
        rust.record(.hint, "variaveis1")
        rust.record(.solved, "variaveis1")
        rust.record(.missed, "preveja1")
        rust.read("chapter:ownership")
        clock.advance(days: 1)
        // Running the tests of an already solved exercise again isn't a day of study.
        rust.record(.solved, "variaveis1")
        #expect(history.days[day("2026-12-15")] == nil)
        log.review(ReviewRef(course: .rust, id: "variaveis1"), .wrong)
        let first = try #require(history.days[day("2026-12-14")])
        #expect(first.solved == ["rust/variaveis1"])
        #expect(first.missed == ["rust/preveja1"])
        #expect(first.read == ["rust/chapter:ownership"])
        #expect(history.days[day("2026-12-15")]?.reviewMissed == ["rust/variaveis1"])
        // Resetting the course doesn't erase the history.
        log.courseWasReset(.rust)
        #expect(history.days.count == 2)
    }
}
