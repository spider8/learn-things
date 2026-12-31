import Foundation
import Testing
@testable import LearnCore

@MainActor
struct StudyLogTests {
    /// A clock the test advances by hand.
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

    private func log(_ root: URL, clock: Clock, seeders: [CourseID: StudyLog.Seeder] = [:]) -> StudyLog {
        StudyLog(url: root.appendingPathComponent("study-log.json"), seeders: seeders, now: { clock.date }, calendar: Self.utc)
    }

    @Test func dayArithmeticCrossesMonthsAndYears() {
        let day = StudyDay(year: 2026, month: 12, day: 30)
        #expect(day.adding(days: 3) == StudyDay(year: 2027, month: 1, day: 2))
        #expect(day.adding(days: 3).description == "2027-01-02")
        #expect(day.days(until: day.adding(days: 60)) == 60)
        #expect(StudyDay(year: 2027, month: 1, day: 2) > day)
    }

    @Test func solvingEntersTheQueueTomorrowOnce() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = Clock("2026-12-14T10:00:00Z")
        let study = log(root, clock: clock)

        study.record(.solved, item: "lifetimes", course: .rust)
        let first = try #require(study.entry(.rust, "lifetimes"))
        #expect(first.solved && first.firstSolved == clock.date && !first.seeded)
        #expect(first.step == 0 && first.due == StudyDay(year: 2026, month: 12, day: 15))
        #expect(!first.isWeak)

        // The tests pass on every run; only the first success counts.
        clock.advance(days: 2)
        study.record(.solved, item: "lifetimes", course: .rust)
        #expect(study.entry(.rust, "lifetimes") == first)
    }

    /// Hiding the hints resets `hintsShown` in progress; the journal keeps that they were seen. The
    /// solution opened after succeeding, just to compare, isn't help.
    @Test func helpCountsOnlyBeforeTheFirstSolve() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let study = log(root, clock: Clock("2026-12-14T10:00:00Z"))

        study.record(.hint, item: "a", course: .go)
        study.record(.solved, item: "a", course: .go)
        study.record(.solution, item: "a", course: .go)
        #expect(study.entry(.go, "a")?.help == .hints)
        #expect(study.entry(.go, "a")?.isWeak == true)

        study.record(.solution, item: "b", course: .go)
        study.record(.hint, item: "b", course: .go)
        study.record(.solved, item: "b", course: .go)
        #expect(study.entry(.go, "b")?.help == .solution)

        study.record(.solved, item: "c", course: .go)
        study.record(.solution, item: "c", course: .go)
        #expect(study.entry(.go, "c")?.help == StudyHelp.none)
        #expect(study.entry(.go, "c")?.isWeak == false)
    }

    /// A wrong prediction never counts as solved in the course, and still comes back in review.
    @Test func aMissEntersTheQueueAndMarksTheItemWeak() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let study = log(root, clock: Clock("2026-12-14T10:00:00Z"))

        study.record(.missed, item: "c03-q2", course: .sql)
        let entry = try #require(study.entry(.sql, "c03-q2"))
        #expect(!entry.solved && entry.missed == 1 && entry.isWeak)
        #expect(entry.step == 0 && entry.due == StudyDay(year: 2026, month: 12, day: 15))
    }

    @Test func entriesSurviveAReloadAndToleratesMissingFields() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = Clock("2026-12-14T10:00:00Z")
        let study = log(root, clock: clock)
        study.record(.hint, item: "x", course: .parsers)
        study.record(.solved, item: "x", course: .parsers)
        study.flush()
        #expect(log(root, clock: clock).entries == study.entries)

        // A file from an earlier version, with fewer fields, is still valid.
        let old = #"{"entries":{"tcp/checksum":{"solved":true}}}"#
        try Data(old.utf8).write(to: root.appendingPathComponent("study-log.json"))
        let reloaded = log(root, clock: clock)
        #expect(reloaded.entry(.tcp, "checksum")?.solved == true)
        #expect(reloaded.entry(.tcp, "checksum")?.help == StudyHelp.none)
    }

    @Test func seedingRunsOnceAndKeepsWhatCoursesRecorded() async throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = Clock("2026-12-14T10:00:00Z")
        let seeds: StudyLog.Seeder = {
            [StudySeed(id: "old", solved: true, help: .hints), StudySeed(id: "live", solved: true), StudySeed(id: "wrong", solved: false, missed: 1)]
        }
        let study = log(root, clock: clock, seeders: [.shell: seeds])
        // The learner opened a hint before the reading finished.
        study.record(.solution, item: "live", course: .shell)

        await study.seedIfNeeded()
        let old = try #require(study.entry(.shell, "old"))
        #expect(old.solved && old.seeded && old.firstSolved == nil && old.step == nil && old.help == .hints)
        #expect(study.entry(.shell, "live")?.help == .solution)
        #expect(study.entry(.shell, "live")?.solved == true)
        #expect(study.entry(.shell, "wrong")?.missed == 1)

        // On the second opening, nothing is read again.
        study.flush()
        let counted = Counter()
        let again = log(root, clock: clock, seeders: [.shell: { counted.hit(); return [] }])
        await again.seedIfNeeded()
        #expect(counted.hits == 0)
    }

    @Test func resettingACourseForgetsItAndReadsWhatIsLeft() async throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = Clock("2026-12-14T10:00:00Z")
        let study = log(root, clock: clock, seeders: [.rust: { [StudySeed(id: "still-solved-in-english", solved: true)] }])
        study.record(.solved, item: "a", course: .rust)
        study.record(.solved, item: "b", course: .go)

        study.courseWasReset(.rust)
        #expect(study.entry(.rust, "a") == nil)
        #expect(study.entry(.go, "b") != nil)
        // Rereading the reset course runs off the main thread.
        for _ in 0..<100 where study.entry(.rust, "still-solved-in-english") == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(study.entry(.rust, "still-solved-in-english")?.seeded == true)
    }

    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        var hits: Int { lock.withLock { count } }
        func hit() { lock.withLock { count += 1 } }
    }
}
