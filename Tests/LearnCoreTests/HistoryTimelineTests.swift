import Foundation
import Testing
@testable import LearnCore

struct HistoryTimelineTests {
    private func day(_ text: String) -> StudyDay { StudyDay(text)! }

    @Test func daysResolveTitlesAndSortWithinTheDay() {
        var record = StudyDayRecord()
        record.solved = ["sql/c01-q1", "rust/b", "rust/a"]
        record.missed = ["sql/c01-q2", "sql/c01-q1"]
        record.read = ["rust/chapter:ownership", "rust/chapter:gone"]
        record.reviewed = ["go/x", "go/y"]
        record.reviewMissed = ["go/y"]
        let catalogs: [CourseID: [StudyItem]] = [
            .rust: [StudyItem(id: "b", title: "Olá, compilador", review: .redo), StudyItem(id: "a", title: "Ficha de cadastro", place: "Ch 1", review: .redo)],
            .sql: [StudyItem(id: "c01-q1", title: "Q1", review: .inline), StudyItem(id: "c01-q2", title: "Q2", review: .inline)],
        ]
        let places: [CourseID: [CoursePlace]] = [.rust: [CoursePlace(route: "chapter:ownership", title: "Ownership")]]
        let days = HistoryTimeline.days([day("2026-12-14"): record, day("2026-12-10"): StudyDayRecord(), day("2026-12-12"): record],
                                        catalogs: catalogs, places: places, order: CourseID.allCases)
        // O dia vazio some; o mais novo vem primeiro.
        #expect(days.map(\.day) == [day("2026-12-14"), day("2026-12-12")])
        let entries = days[0].entries
        // Os cursos na ordem do app (SQL antes de Rust); em cada um, lidos, acertos e erros, na ordem
        // do curso e não na do alfabeto.
        #expect(entries.map(\.target) == ["c01-q1", "c01-q2", "chapter:ownership", "chapter:gone", "b", "a"])
        #expect(entries.map(\.kind) == [.right, .missed, .read, .read, .solved, .solved])
        // Um capítulo que o curso não conhece mais fica sem título.
        #expect(entries[3].title == nil)
        #expect(entries[2].title == "Ownership")
        #expect(entries[5].place == "Ch 1")
        #expect(days[0].reviewed == 2)
        #expect(days[0].reviewedRight == 1)
        #expect(days[0].activityCount == 4 + 2 + 2)
    }

    @Test func weeksStartOnMondayAndEndWithTodaysWeek() {
        // 14 de dezembro de 2026 é uma segunda.
        #expect(day("2026-12-14").weekdayFromMonday == 0)
        #expect(day("2026-12-20").weekdayFromMonday == 6)
        let weeks = HistoryTimeline.weeks(endingWith: day("2026-12-16"), count: 3)
        #expect(weeks.count == 3)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(weeks[2].first == day("2026-12-14"))
        #expect(weeks[2].last == day("2026-12-20"))
        #expect(weeks[0].first == day("2026-11-30"))
    }

    @Test func summaryCountsWhatWasDone() {
        var record = StudyDayRecord()
        #expect(record.summary(.en) == "")
        record.solved = ["rust/a"]
        record.missed = ["rust/a", "rust/b"]
        record.read = ["sql/chapter:c20"]
        #expect(record.summary(.en) == "2 exercises and questions, 1 chapter")
        record.reviewed = ["go/x"]
        #expect(record.summary(.pt) == "2 exercícios e perguntas, 1 capítulo, 1 revisão")
    }
}
