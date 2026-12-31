import CodeCore
import Foundation
import LearnCore
import LearnUI
import PieceCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import ParsersUI
@testable import PieceUI
@testable import RustUI
@testable import SQLUI
@testable import ShellUI

/// What the screens of all courses have in common: the arrows, the read mark and the sidebar.
@MainActor @Suite(.serialized) struct CourseScreensTests {
    static func code(_ spec: CourseSpec, _ language: AppLanguage = .pt) throws -> CodeUI.CourseModel {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return try CodeUI.CourseModel(spec: spec, language: language, route: nil, launch: launch, study: .none(spec.id))
    }

    static func parsers() throws -> ParsersUI.CourseModel {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return try ParsersUI.CourseModel(language: .pt, launch: launch, study: .none(.parsers))
    }

    @Test func theArrowsFollowTheSidebar() throws {
        let rust = try Self.code(.rust)
        defer { withExtendedLifetime(rust) {} }
        let (first, second) = (rust.course.chapters[0], rust.course.chapters[1])
        let last = try #require(first.exercises.last)
        rust.route = .exercise(last.id)
        #expect(rust.steps?.next?.key == "chapter:" + second.id)
        rust.open(step: "chapter:" + second.id)
        #expect(rust.steps?.previous?.key == "exercise:" + last.id)
        rust.route = .playground
        #expect(rust.steps == nil)

        let parsers = try Self.parsers()
        defer { withExtendedLifetime(parsers) {} }
        let keys = parsers.path.map(\.key)
        #expect(Set(keys).count == Catalog.chapterCount + parsers.book.exercises.count)
        #expect(CourseSteps(parsers.path, at: "chapter:generalizados")?.next?.key.hasPrefix("exercise:") == true)
        #expect(CourseSteps(parsers.path, at: "chapter:producao")?.previous?.key.hasPrefix("exercise:") == true)

        let sql = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(sql) {} }
        let sidebar = (sql.catalog.parts.flatMap(\.items).map(\.route.key)) + sql.book.exercises.map { "exercise:" + $0.id }
        #expect(sql.path.map(\.key) == sidebar)
    }

    /// In Parsers a chapter only got marked on its own, and there was no way to unmark it.
    @Test func parsersChaptersCanBeUnread() throws {
        let app = try Self.parsers()
        defer { withExtendedLifetime(app) {} }
        app.setChapterRead("pratt", true)
        #expect(app.isRead("pratt"))
        app.setChapterRead("pratt", false)
        #expect(!app.isRead("pratt"))
    }

    /// The shared pieces apply to every sidebar: a `Section("…")` title comes out at 2.2:1, and
    /// each course had its own read mark.
    @Test func theSidebarsShareTheirParts() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources")
        let sidebars = ["TCPUI/TCPCourse", "DatabaseUI/DatabaseCourse", "EditorUI/EditorCourse", "BrowserUI/BrowserCourse",
                        "ProjectionUI/ProjectionCourse", "SQLUI/Sidebar", "ParsersUI/Sidebar", "CodeUI/CourseHost", "LearnThings/LibraryView"]
        for name in sidebars {
            let text = try String(contentsOf: sources.appendingPathComponent(name + ".swift"), encoding: .utf8)
            #expect(text.contains("SidebarGroup("), "\(name)")
            #expect(text.firstMatch(of: /[^A-Za-z.]Section[ (]/) == nil, "\(name): group without a readable title")
            if name != "LearnThings/LibraryView" { #expect(text.contains("ReadMark()"), "\(name): the read mark") }
        }
    }

    /// Switching language in the middle of an exercise showed the starter code, without saying the
    /// other code was still there.
    @Test func theOtherLanguageCodeIsMentionedUntilThisOneIsWritten() throws {
        let folder = LearnResources.temporary("other-language-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (pt, en) = (folder.appendingPathComponent("progresso.json"), folder.appendingPathComponent("progress-en.json"))
        let mine = CodeUI.ProgressStore(url: pt)
        mine.update("a") { $0.code = "let x" }
        mine.update("b") { $0.solved = true }
        mine.flush()
        let other = CodeUI.ProgressStore(url: en)
        #expect(other.hasCodeInOtherLanguage("a"))
        #expect(!other.hasCodeInOtherLanguage("b") && !other.hasCodeInOtherLanguage("c"))
        #expect(!mine.hasCodeInOtherLanguage("a"))
        let pieces = PieceProgressStore(url: folder.appendingPathComponent("vazio.json"))
        #expect(!pieces.hasCodeInOtherLanguage("a"))

        let rust = try Self.code(.rust)
        defer { withExtendedLifetime(rust) {} }
        let session = CodeUI.ExerciseSession(exercise: try #require(rust.course.exercises.first), app: rust)
        #expect(!session.keepsOtherCode)
    }

    /// The button shows "⌘↩": the shortcut works with focus outside the editor and without relying
    /// on the menu.
    @Test func everyTestButtonOwnsItsShortcut() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources")
        for name in ["CodeUI/ExerciseView", "PieceUI/CheckpointView", "ParsersUI/ExerciseView", "SQLUI/Exercises/ExerciseView"] {
            let text = try String(contentsOf: sources.appendingPathComponent(name + ".swift"), encoding: .utf8)
            let (hints, shortcuts) = (text.matches(of: /KeyHint\(keys: "⌘↩"\)/).count, text.matches(of: /\.keyboardShortcut\(\.(run|return, modifiers: \.command)\)/).count)
            #expect(hints > 0 && shortcuts == hints, "\(name): \(hints) dicas, \(shortcuts) atalhos")
        }
    }
}
