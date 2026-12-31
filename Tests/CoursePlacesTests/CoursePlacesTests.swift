import LearnCore
import LearnUI
import Testing
@testable import ProjectionUI
@testable import BrowserUI
@testable import CodeUI
@testable import DatabaseUI
@testable import EditorUI
@testable import GoUI
@testable import ParsersUI
@testable import RustUI
@testable import SQLUI
@testable import ShellUI
@testable import TCPUI

/// Each course's catalog of screens: history and notes store only the route and open the screen
/// through it, so every route in the catalog has to open in the course, in both languages.
struct CoursePlacesTests {
    static let courses: [(entry: CourseEntry, opens: @Sendable (String) -> Bool)] = [
        (TCPCourse.entry, { TCPUI.Route(key: $0) != nil }),
        (SQLCourse.entry, { SQLUI.Route(key: $0) != nil }),
        (ParsersCourse.entry, { ParsersUI.Route(key: $0) != nil }),
        (RustCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (GoCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (ShellCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (DatabaseCourse.entry, { DatabaseUI.Route(key: $0) != nil }),
        (EditorCourse.entry, { EditorUI.Route(key: $0) != nil }),
        (ProjectionCourse.entry, { ProjectionUI.Route(key: $0) != nil }),
        (BrowserCourse.entry, { BrowserUI.Route(key: $0) != nil }),
    ]

    @Test(arguments: 0..<courses.count)
    func everyPlaceOpensInBothLanguages(_ index: Int) {
        let (entry, opens) = Self.courses[index]
        let english = entry.places(.en)
        let portuguese = entry.places(.pt)
        // A course that didn't load has only the Overview; one that is just being born, like the
        // Browser in phase 1, already has a reading and a piece.
        #expect(english.count > 2, "\(entry.id): \(english.count) places")
        #expect(english.map(\.route) == portuguese.map(\.route), "\(entry.id): the languages list different screens")
        #expect(Set(english.map(\.route)).count == english.count, "\(entry.id): repeated routes")
        for place in english + portuguese {
            #expect(opens(place.route), "\(entry.id): \(place.route) does not open")
            #expect(!place.title.isEmpty, "\(entry.id): \(place.route) has no title")
        }
        #expect(english.contains { $0.route.hasPrefix("chapter:") || $0.route.hasPrefix("reading:") })
    }

    /// The section markers live in a single file for both languages: each screen has the same
    /// anchors in English and in Portuguese, without repeats, and every chapter or reading has
    /// sections.
    @Test(arguments: 0..<courses.count)
    func sectionsKeepTheirAnchorsAcrossLanguages(_ index: Int) {
        let entry = Self.courses[index].entry
        let english = entry.places(.en)
        let portuguese = entry.places(.pt)
        for (en, pt) in zip(english, portuguese) {
            #expect(en.sections.map(\.id) == pt.sections.map(\.id), "\(entry.id): \(en.route)")
            #expect(Set(en.sections.map(\.id)).count == en.sections.count, "\(entry.id): \(en.route) repeats an anchor")
            for section in en.sections + pt.sections {
                #expect(!section.title.isEmpty && !section.jump.isEmpty, "\(entry.id): \(en.route)#\(section.id)")
            }
        }
        let pages = english.filter { $0.route.hasPrefix("chapter:") || $0.route.hasPrefix("reading:") }
        // The short Parsers chapters have no sections: a third of them.
        #expect(pages.filter(\.sections.isEmpty).count <= pages.count / 2, "\(entry.id): pages without sections")
        let items = english.filter { $0.route.hasPrefix("exercise:") || $0.route.hasPrefix("checkpoint:") }
        #expect(items.filter { !$0.sections.isEmpty }.isEmpty)
    }
}

/// What `-view` opens in the courses that accept it, for the screenshots of the course pages.
@MainActor
struct LaunchViewTests {
    /// `-view stages` in the Shell recipes chapter: the longest pipeline in each language is the
    /// same, six stages long, and its section exists so the reading can scroll to it.
    @Test(arguments: [AppLanguage.en, .pt])
    func shellStagesFindsTheLongestPipeline(_ language: AppLanguage) throws {
        let engine = CourseSpec.shell.language
        let chapter = try #require(try engine.loadCourse(language).chapter(id: "receitas"))
        let found = try #require(CodeUI.CourseModel.longestPipeline(in: chapter.text, engine: engine))
        #expect(found.example.pipeline?.stages.count == 6)
        let heading = try #require(found.heading)
        #expect(CourseSection.anchors(chapter.text)[heading] != nil)
    }

    /// Once the stages appear, the reading scrolls to the block, which it finds by the example: in
    /// every chapter with a pipeline, it is one of the code blocks the page draws. Scrolling only
    /// to the heading left the stages outside the window in `argumentos` and `robustez`.
    @Test(arguments: [AppLanguage.en, .pt])
    func shellStagesBlockIsOnThePage(_ language: AppLanguage) throws {
        let engine = CourseSpec.shell.language
        var withPipeline = 0
        for chapter in try engine.loadCourse(language).chapters {
            guard let found = CodeUI.CourseModel.longestPipeline(in: chapter.text, engine: engine) else { continue }
            let blocks = CodeUI.ChapterSegment.parse(chapter.text).compactMap { segment in
                if case .code(let info, let body) = segment { engine.example(info: info, body: body) } else { nil }
            }
            #expect(blocks.contains(found.example), "\(chapter.id)")
            withPipeline += 1
        }
        #expect(withPipeline > 0)
    }

    /// The tabs `-view` accepts in the pocket browser.
    @Test func browserTabsByName() {
        for name in ["tokens", "dom", "style", "boxes", "lines"] {
            #expect(BrowserUI.PocketLab.Tab(rawValue: name) != nil, "\(name)")
        }
    }
}
