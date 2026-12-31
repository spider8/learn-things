import Foundation
import Testing
@testable import LearnCore

struct StudyScheduleTests {
    private let today = StudyDay(year: 2026, month: 12, day: 14)

    private func entry(step: Int? = nil, due: Int? = nil, solved: Bool = true, help: StudyHelp = .none, missed: Int = 0) -> StudyEntry {
        var e = StudyEntry()
        e.solved = solved
        e.help = help
        e.missed = missed
        e.step = step
        e.due = due.map { today.adding(days: $0) }
        return e
    }

    @Test func rightClimbsTheLadderAndWrongGoesBackToTomorrow() {
        var e = entry(step: 0, due: 0)
        var gaps: [Int] = []
        for _ in 0..<7 {
            e = StudySchedule.apply(.right, to: e, on: today)
            gaps.append(today.days(until: e.due!))
        }
        #expect(gaps == [3, 7, 21, 60, 120, 120, 120])
        #expect(e.streak == 7 && e.lastReviewed == today)

        let missed = StudySchedule.apply(.wrong, to: e, on: today)
        #expect(missed.step == 0 && missed.due == today.adding(days: 1))
        #expect(missed.streak == 0 && missed.missed == e.missed + 1)

        let hard = StudySchedule.apply(.hard, to: entry(step: 2, due: 0), on: today)
        #expect(hard.step == 2 && hard.due == today.adding(days: 7) && hard.streak == 0)
    }

    /// An item that never went through review starts at the first step.
    @Test func aFirstReviewStartsFromTheFirstStep() {
        let first = StudySchedule.apply(.right, to: entry(), on: today)
        #expect(first.step == 1 && first.due == today.adding(days: 3))
    }

    @Test func twoRightReviewsInARowClearAWeakSpot() {
        var e = entry(step: 0, due: 0, help: .solution)
        #expect(e.isWeak)
        e = StudySchedule.apply(.right, to: e, on: today)
        #expect(e.isWeak)
        e = StudySchedule.apply(.right, to: e, on: today)
        #expect(!e.isWeak)
    }

    private func items(_ ids: [String], _ review: StudyItem.Review = .inline) -> [StudyItem] {
        ids.map { StudyItem(id: $0, title: $0, review: review) }
    }

    @Test func dueItemsComeFirstMostOverdueFirstThenAFewNewOnes() {
        let entries: [String: StudyEntry] = [
            "sql/later": entry(step: 1, due: 2),
            "sql/today": entry(step: 1, due: 0),
            "sql/overdue": entry(step: 2, due: -3),
            "sql/old-clean": entry(),
            "sql/old-weak": entry(help: .hints),
            "sql/hint-only": entry(solved: false, help: .hints),
        ] + (1...8).map { ("sql/new\($0)", entry()) }.reduce(into: [:]) { $0[$1.0] = $1.1 }
        let catalog = items(["later", "today", "overdue", "old-clean", "old-weak", "hint-only"] + (1...8).map { "new\($0)" })
        let queue = StudySchedule.queue(entries: entries, catalogs: [(.sql, catalog)], today: today)
        #expect(queue.map(\.id) == ["overdue", "today", "old-weak", "old-clean", "new1", "new2", "new3"])
    }

    @Test func theDayHasALimitAndExercisesTakeAtMostHalf() {
        let many = (1...30).map { "q\($0)" }
        let redo = (1...30).map { "e\($0)" }
        var entries: [String: StudyEntry] = [:]
        for id in many { entries["sql/\(id)"] = entry(step: 0, due: 0) }
        for id in redo { entries["go/\(id)"] = entry(step: 0, due: -1) }
        let catalogs: [(CourseID, [StudyItem])] = [(.go, items(redo, .redo)), (.sql, items(many))]

        let inlineOnly = StudySchedule.queue(entries: entries, catalogs: catalogs, today: today)
        #expect(inlineOnly.count == 15 && inlineOnly.allSatisfy { $0.course == .sql })

        let both = StudySchedule.queue(entries: entries, catalogs: catalogs, today: today, allowed: [.inline, .redo])
        #expect(both.count == 15)
        #expect(both.count { $0.course == .go } == 7)
    }

    @Test func coursesAlternateWhenTheyCan() {
        let refs = [ReviewRef(course: .sql, id: "1"), ReviewRef(course: .sql, id: "2"), ReviewRef(course: .sql, id: "3"),
                    ReviewRef(course: .rust, id: "a"), ReviewRef(course: .go, id: "x")]
        #expect(StudySchedule.interleave(refs).map(\.id) == ["1", "a", "2", "x", "3"])
    }

    @Test func nextDueSaysWhenAndHowMany() {
        let entries = ["sql/a": entry(step: 1, due: 3), "sql/b": entry(step: 1, due: 3), "sql/c": entry(step: 2, due: 9), "sql/d": entry(step: 0, due: 0)]
        let next = StudySchedule.nextDue(entries: entries, catalogs: [(.sql, items(["a", "b", "c", "d"]))], after: today)
        #expect(next?.day == today.adding(days: 3) && next?.count == 2)
    }
}

private func + (a: [String: StudyEntry], b: [String: StudyEntry]) -> [String: StudyEntry] {
    a.merging(b) { x, _ in x }
}

extension StudyScheduleTests {
    /// Answering an item doesn't make room for another: the day's limit counts what was already reviewed.
    @Test func whatWasReviewedTodayCountsAgainstTheDay() {
        var entries: [String: StudyEntry] = [:]
        for n in 1...20 { entries["sql/d\(n)"] = entry(step: 0, due: 0) }
        for n in 1...8 { entries["sql/n\(n)"] = entry() }
        let catalog: [(CourseID, [StudyItem])] = [(.sql, items((1...20).map { "d\($0)" } + (1...8).map { "n\($0)" }))]

        var queue = StudySchedule.queue(entries: entries, catalogs: catalog, today: today)
        #expect(queue.count == 15)
        for ref in queue.prefix(3) {
            let key = StudyLog.key(ref.course, ref.id)
            entries[key] = StudySchedule.apply(.right, to: entries[key]!, on: today)
        }
        queue = StudySchedule.queue(entries: entries, catalogs: catalog, today: today)
        #expect(queue.count == 12)

        // New ones: five a day, even after some have been answered.
        var fresh = entries.filter { $0.key.hasPrefix("sql/n") }
        let freshCatalog: [(CourseID, [StudyItem])] = [(.sql, items((1...8).map { "n\($0)" }))]
        for ref in StudySchedule.queue(entries: fresh, catalogs: freshCatalog, today: today).prefix(2) {
            let key = StudyLog.key(ref.course, ref.id)
            fresh[key] = StudySchedule.apply(.wrong, to: fresh[key]!, on: today)
        }
        #expect(StudySchedule.queue(entries: fresh, catalogs: freshCatalog, today: today).count == 3)
    }
}
