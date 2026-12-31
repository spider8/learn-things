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
        // Most recent first; a route with ":" comes back whole.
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

    @Test func sectionsAreMarkedApartFromThePage() throws {
        let root = try folder()
        let clock = Clock()
        let first = notes(root, clock)
        first.toggleSection("c20-5", .sql, "chapter:c20")
        first.toggleSection("c20-2", .sql, "chapter:c20")
        first.toggleSection("s4", .rust, "chapter:ownership")
        first.toggleSection("s4", .rust, "chapter:ownership")
        first.flush()

        let second = notes(root, clock)
        let locks = try #require(second.note(.sql, "chapter:c20"))
        #expect(locks.sections == ["c20-5", "c20-2"])
        #expect(!locks.bookmarked)
        #expect(locks.hasBookmark)
        // With the only section unmarked, a screen with nothing else leaves the file.
        #expect(second.note(.rust, "chapter:ownership") == nil)
        #expect(second.bookmarkedRoutes(.sql) == ["chapter:c20"])
        #expect(second.bookmarkedRoutes(.rust).isEmpty)
    }

    /// A note alone doesn't count as a bookmark in the sidebar.
    @Test func bookmarkedRoutesLeaveNotesOut() throws {
        let notes = notes(try folder(), Clock())
        notes.setText("só texto", .go, "chapter:goroutines")
        notes.toggleBookmark(.go, "exercise:canais1")
        notes.toggleSection("s1", .go, "chapter:erros")
        notes.toggleBookmark(.sql, "chapter:c01")
        #expect(notes.bookmarkedRoutes(.go) == ["exercise:canais1", "chapter:erros"])
    }

    /// A file from before sections still opens the same.
    @Test func aFileWithoutSectionsStillLoads() throws {
        let root = try folder()
        let json = #"{"pages":{"tcp/reading:camadas":{"bookmarked":true,"text":"","created":787000000,"modified":787000000}}}"#
        try json.write(to: root.appendingPathComponent("notes.json"), atomically: true, encoding: .utf8)
        let note = try #require(notes(root, Clock()).note(.tcp, "reading:camadas"))
        #expect(note.bookmarked)
        #expect(note.sections.isEmpty)
    }

    @Test func markdownSectionsAreNumberedByPosition() {
        let text = """
        Intro.

        ## Moves and `Copy`

        ```rust
        ## not a heading
        ```

        ## Borrowing
        """
        let sections = CourseSection.markdown(text)
        #expect(sections.map(\.id) == ["s1", "s2"])
        #expect(sections.map(\.title) == ["Moves and Copy", "Borrowing"])
        #expect(sections.map(\.jump) == ["Moves and `Copy`", "Borrowing"])
        #expect(CourseSection.anchors(text) == ["Moves and `Copy`": "s1", "Borrowing": "s2"])
    }
}
