import Foundation
import Testing
@testable import LearnCore

struct NotesExportTests {
    let date = Date(timeIntervalSinceReferenceDate: 787_400_000)

    private func page(_ course: CourseID, _ route: String, bookmarked: Bool = false, sections: [String] = [], text: String = "") -> NotedPage {
        var note = PageNote(at: date)
        note.bookmarked = bookmarked
        note.sections = sections
        note.text = text
        return NotedPage(course: course, route: route, note: note)
    }

    private let places: [CourseID: [CoursePlace]] = [
        .sql: [
            CoursePlace(route: "chapter:c01", title: "1. O modelo relacional"),
            CoursePlace(route: "chapter:c20", title: "20. Locks", sections: [
                CourseSection(id: "c20-2", title: "Locks de linha"),
                CourseSection(id: "c20-5", title: "NOWAIT, SKIP LOCKED e filas de tarefas"),
            ]),
        ],
        .rust: [CoursePlace(route: "exercise:variaveis1", title: "Variáveis", place: "Básico")],
    ]

    @Test func coursesAndPagesFollowTheCourseOrder() {
        let pages = [
            page(.rust, "exercise:variaveis1", text: "Errei o &mut"),
            page(.sql, "chapter:c20", sections: ["c20-5", "c20-2"]),
            page(.sql, "chapter:c01", bookmarked: true),
        ]
        let text = NotesExport.markdown(pages, places: places, courses: [.tcp, .sql, .rust], language: .pt, date: date)
        let headings = text.components(separatedBy: "\n").filter { $0.hasPrefix("#") }
        #expect(headings == ["# Marcadores e notas", "## SQL", "### 1. O modelo relacional", "### 20. Locks", "## Rust", "### Variáveis"])
        // Sections in screen order, not in the order they were marked.
        #expect(text.contains("Seções marcadas:\n\n- Locks de linha\n- NOWAIT, SKIP LOCKED e filas de tarefas\n"))
        #expect(text.contains("Básico · editada em"))
        #expect(text.contains("> Errei o &mut"))
    }

    @Test func noteKeepsItsLinesAndEscapesMarkdownAtTheirStart() {
        let pages = [page(.rust, "exercise:variaveis1", text: "# não é título\n\n> nem citação\nlinha comum")]
        let text = NotesExport.markdown(pages, places: places, courses: [.rust], language: .en, date: date)
        #expect(text.contains("> \\# não é título\n>\n> \\> nem citação\n> linha comum"))
    }

    @Test func unknownPagesAndSectionsKeepTheirIDs() {
        let pages = [
            page(.sql, "chapter:c99", bookmarked: true),
            page(.sql, "chapter:c20", sections: ["c20-9"]),
        ]
        let text = NotesExport.markdown(pages, places: places, courses: [.sql], language: .en, date: date)
        #expect(text.contains("### 20. Locks"))
        #expect(text.contains("- c20-9\n"))
        #expect(text.contains("### chapter:c99\n\nthe course no longer has this page · Bookmarked"))
        // The unknown screen goes at the end of the course.
        #expect(text.range(of: "### chapter:c99")!.lowerBound > text.range(of: "### 20. Locks")!.lowerBound)
    }

    @Test func bothLanguagesAndNothingToExport() {
        let english = NotesExport.markdown([], places: places, courses: CourseID.allCases, language: .en, date: date)
        #expect(english.hasPrefix("# Bookmarks and Notes\n\nExported from Learn Things on "))
        #expect(english.hasSuffix("Nothing bookmarked or noted yet.\n"))
        #expect(!english.contains("##"))
        let portuguese = NotesExport.markdown([], places: places, courses: CourseID.allCases, language: .pt, date: date)
        #expect(portuguese.hasPrefix("# Marcadores e notas\n\nExportado do Learn Things em "))
        #expect(NotesExport.fileName(language: .pt, date: date).hasPrefix("Learn Things — marcadores e notas 2025-"))
        #expect(NotesExport.fileName(language: .en, date: date).hasSuffix(".md"))
    }
}
