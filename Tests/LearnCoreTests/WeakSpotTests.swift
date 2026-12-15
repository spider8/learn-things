import Foundation
import Testing
@testable import LearnCore

struct WeakSpotTests {
    private func entry(solved: Bool = true, help: StudyHelp = .none, missed: Int = 0, streak: Int = 0) -> StudyEntry {
        var e = StudyEntry()
        e.solved = solved
        e.help = help
        e.missed = missed
        e.streak = streak
        return e
    }

    @Test func listsHelpedAndMissedItemsWorstFirst() {
        let items: [StudyItem] = ["clean", "hinted", "solution", "missed", "learned", "unknown"].map {
            StudyItem(id: $0, title: $0.uppercased(), review: .redo)
        }
        let entries: [String: StudyEntry] = [
            "go/clean": entry(),
            "go/hinted": entry(help: .hints),
            "go/solution": entry(help: .solution),
            "go/missed": entry(solved: false, missed: 1),
            "go/learned": entry(help: .solution, streak: 2),
            // Uma entrada sem item no catálogo (um exercício que saiu do curso) não aparece.
            "go/gone": entry(help: .solution),
            // A dica aberta num item que ainda não foi resolvido não o torna fraco.
            "go/unknown": entry(solved: false, help: .hints),
        ]
        let spots = WeakSpot.list(entries: entries, catalogs: [(.go, items)])
        #expect(spots.map(\.item.id) == ["solution", "missed", "hinted"])
        #expect(spots.map { $0.reason(.pt) } == ["viu a solução", "respondeu errado", "usou dicas"])
        #expect(spots.first?.id == "go/solution")
    }

    /// Um item que não volta na revisão nunca seria acertado nela, e a lista promete que ele sai.
    @Test func leavesOutItemsThatNeverComeBackInReview() {
        let items = [
            StudyItem(id: "bytestream", title: "ByteStream", review: .never),
            StudyItem(id: "quiz", title: "Quiz", review: .inline),
        ]
        let entries = ["tcp/bytestream": entry(help: .solution), "tcp/quiz": entry(solved: false, missed: 1)]
        let spots = WeakSpot.list(entries: entries, catalogs: [(.tcp, items)])
        #expect(spots.map(\.item.id) == ["quiz"])
    }

    @Test func coursesKeepTheirOrder() {
        let one = [StudyItem(id: "a", title: "A", review: .redo)]
        let entries = ["sql/a": entry(help: .hints), "tcp/a": entry(help: .hints)]
        let spots = WeakSpot.list(entries: entries, catalogs: [(.tcp, one), (.sql, one)])
        #expect(spots.map(\.course) == [.tcp, .sql])
    }
}
