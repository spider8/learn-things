import Foundation
import Testing
@testable import LearnCore

@MainActor
struct PageNotesTests {
    final class Clock {
        var date = Date(timeIntervalSinceReferenceDate: 787_000_000)
        func advance(_ seconds: Double) { date += seconds }
    }

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func notes(_ root: URL, _ clock: Clock) -> PageNotes {
        PageNotes(url: root.appendingPathComponent("notes.json"), now: { clock.date })
    }

    @Test func bookmarkAndTextLiveApartAndSurviveAReload() throws {
        let root = try folder()
        let clock = Clock()
        let first = notes(root, clock)
        first.toggleBookmark(.sql, "chapter:c20")
        clock.advance(60)
        first.setText("Reler SKIP LOCKED", .sql, "chapter:c20")
        first.setText("Errei por causa do & no &mut", .rust, "exercise:variaveis1")
        first.flush()

        let second = notes(root, clock)
        let locks = try #require(second.note(.sql, "chapter:c20"))
        #expect(locks.bookmarked)
        #expect(locks.text == "Reler SKIP LOCKED")
        #expect(locks.modified == locks.created + 60)
        let rust = try #require(second.note(.rust, "exercise:variaveis1"))
        #expect(!rust.bookmarked)
        // A mais recente primeiro; a rota com ":" volta inteira.
        #expect(second.all.map(\.route) == ["exercise:variaveis1", "chapter:c20"])
        #expect(second.all.first?.course == .rust)
    }

    @Test func aPageWithNeitherBookmarkNorTextGoesAway() throws {
        let root = try folder()
        let clock = Clock()
        let notes = notes(root, clock)
        notes.setText("algo", .go, "chapter:canais")
        notes.setText("   \n", .go, "chapter:canais")
        #expect(notes.note(.go, "chapter:canais") == nil)
        notes.toggleBookmark(.tcp, "reading:camadas")
        notes.setText("nota", .tcp, "reading:camadas")
        notes.setBookmarked(false, .tcp, "reading:camadas")
        #expect(notes.note(.tcp, "reading:camadas")?.text == "nota")
        notes.setText("", .tcp, "reading:camadas")
        #expect(notes.pages.isEmpty)
        notes.flush()
        let text = try String(contentsOf: root.appendingPathComponent("notes.json"), encoding: .utf8)
        #expect(text == #"{"pages":{}}"#)
    }

    @Test func settingTheSameValueDoesNotTouchTheDate() throws {
        let root = try folder()
        let clock = Clock()
        let notes = notes(root, clock)
        notes.setText("a", .shell, "welcome")
        let before = notes.note(.shell, "welcome")?.modified
        clock.advance(30)
        notes.setText("a", .shell, "welcome")
        notes.setBookmarked(false, .shell, "welcome")
        #expect(notes.note(.shell, "welcome")?.modified == before)
    }
}
