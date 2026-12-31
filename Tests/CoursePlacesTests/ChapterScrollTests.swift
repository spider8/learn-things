import AppKit
import LearnCore
import LearnUI
import ParsersCore
import SwiftUI
import TestWindows
import Testing
@testable import CodeUI
@testable import GoUI
@testable import ParsersUI
@testable import PieceUI
@testable import SQLUI
@testable import TCPUI

/// Scrolling a chapter on the real screens: it returns to the reading position, opens at the
/// requested section and isn't pulled back to the section after the learner scrolls.
@MainActor @Suite(.serialized) struct ChapterScrollTests {
    @Test(.timeLimit(.minutes(6))) func parsers() async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try ParsersUI.CourseModel(language: .pt, launch: launch, study: .none(.parsers))
        defer { withExtendedLifetime(app) {} }
        let chapters = app.guide.chapters.filter { $0.headings.count > 3 }
        let navigator = ParsersUI.Navigator(start: .chapter(chapters[0].id))
        try await check(
            ParsersPage().environment(navigator).environment(app),
            sections: chapters[1].headings.map(\.anchor)
        ) { navigator.go(.chapter(chapters[$0].id), anchor: $1) }
    }

    @Test(.timeLimit(.minutes(6))) func parsersLibrary() async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try ParsersUI.CourseModel(language: .pt, launch: launch, study: .none(.parsers))
        defer { withExtendedLifetime(app) {} }
        let chapter = try #require(app.guide.chapters.first { $0.headings.count > 3 })
        let navigator = ParsersUI.Navigator(start: .chapter(chapter.id))
        try await check(
            ParsersPage().environment(navigator).environment(app),
            sections: LibraryPage.Section.allCases.map(\.rawValue)
        ) { navigator.go($0 == 0 ? .chapter(chapter.id) : .library, anchor: $1) }
    }

    @Test(.timeLimit(.minutes(6))) func code() async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: .go, language: .pt, route: nil, launch: launch, study: .none(.go))
        defer { withExtendedLifetime(app) {} }
        let chapters = app.course.chapters.filter { CourseSection.markdown($0.text).count > 3 }
        app.route = .chapter(chapters[0].id)
        try await check(
            CodePage().environment(app).environment(\.codeLanguage, app.engine),
            sections: CourseSection.markdown(chapters[1].text).map(\.jump)
        ) {
            app.route = .chapter(chapters[$0].id)
            app.readingJump = $1
        }
    }

    @Test(.timeLimit(.minutes(6))) func pieces() async throws {
        let app = try LabPiecesTests.withSolutions {
            try TCPUI.CourseModel(language: .pt, route: "network", launch: $0, study: .none(.tcp))
        }
        defer { withExtendedLifetime(app) {} }
        let readings = app.parts.flatMap(\.readings).filter { CourseSection.markdown($0.text).count > 3 }
        app.openReading(readings[0].id)
        try await check(
            PiecePage(app: app).environment(app).environment(\.courseFigures, TCPFigures.all).environment(app.lab),
            sections: CourseSection.markdown(readings[1].text).map(\.jump)
        ) {
            app.openReading(readings[$0].id)
            app.readingJump = $1
        }
    }

    /// The lazy stack estimates the chapter's height, and the estimate can shrink to less than the
    /// page has already scrolled: the column went blank. The page returns to the line that was in
    /// view.
    @Test(.timeLimit(.minutes(2))) func aSQLPagePastTheEndComesBack() async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let chapter = try #require(app.guide.chapter(id: "c22"))
        let page = SQLUI.ChapterView(chapter: chapter, places: app.study.readingPlaces, anchor: "c22-x3")
            .environment(app).environment(SQLUI.Navigator(start: .chapter("c22"))).environment(\.appLanguage, .pt)
        let window = OffscreenWindow(NSSize(width: 890, height: 800), styleMask: .borderless)
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 890, height: 800))
        window.orderBack(nil)
        defer { window.close() }
        func settle() async throws {
            for _ in 0..<30 {
                try await Task.sleep(for: .milliseconds(50))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }

        try await settle()
        let content = try #require(window.contentView)
        let scroll = try #require(scrolls(content).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        let row = app.study.readingPlaces["c22"].row
        #expect(row != nil)
        let end = scroll.documentView?.frame.height ?? 0
        scroll.contentView.scroll(to: NSPoint(x: 0, y: end + 3000))
        scroll.reflectScrolledClipView(scroll.contentView)
        try await settle()
        #expect(scroll.contentView.bounds.minY < end / 2)
        #expect(app.study.readingPlaces["c22"].row == row)
    }

    /// Going to the end of the chapter, changing the width three times, coming back and shrinking
    /// the window: the reading position jumped to the end. The whole course screen, with the
    /// sidebar and the panel.
    @Test(.timeLimit(.minutes(9)), arguments: [false, true]) func aVisitToTheEndDoesNotPullThePageBack(_ byJumping: Bool) async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let navigator = SQLUI.Navigator(start: .chapter("c20"), goReplacesAnchor: true)
        let suite = NSTemporaryDirectory() + "ChapterScrollTests-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        let page = CourseWindow(SQLHost(app: app, navigator: navigator, startsServer: false)).defaultAppStorage(settings).environment(\.appLanguage, .pt)
        let wide = NSSize(width: 1440, height: 900), narrow = NSSize(width: 1060, height: 732)
        let window = OffscreenWindow(wide)
        window.contentView = NSHostingView(rootView: page)
        window.orderBack(nil)
        defer { window.close() }
        func resize(_ size: NSSize) { window.setFrame(NSRect(origin: window.frame.origin, size: size), display: true) }
        resize(wide)
        func settle(_ milliseconds: Int) async throws {
            for _ in 0..<(milliseconds / 50) {
                try await Task.sleep(for: .milliseconds(50))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        func scroll() throws -> NSScrollView {
            let content = try #require(window.contentView)
            return try #require(scrolls(content).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        }
        /// Little by little, like someone reading. A wheel event won't do: with the Mac's display
        /// off, the page doesn't move.
        func roll(_ step: CGFloat, until done: (NSScrollView) -> Bool) async throws {
            for _ in 0..<4000 {
                let view = try scroll()
                if done(view) { return }
                let clip = view.contentView, top = -view.contentInsets.top
                let end = max(top, (view.documentView?.frame.height ?? 0) - clip.bounds.height)
                clip.scroll(to: NSPoint(x: 0, y: min(max(clip.bounds.minY + step, top), end)))
                view.reflectScrolledClipView(clip)
                try await Task.sleep(for: .milliseconds(16))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }
        func atEnd(_ view: NSScrollView) -> Bool { view.contentView.bounds.maxY > (view.documentView?.frame.height ?? 0) - 4 }
        /// The lines on screen, from the views AppKit shows, without going through what the app
        /// says was read.
        func onScreen() throws -> [String] {
            func markers(_ view: NSView) -> [LearnUI.RowMarker.Marker] { ((view as? LearnUI.RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers) }
            let clip = try scroll().contentView
            return markers(clip).filter { !$0.isHiddenOrHasHiddenAncestor && $0.convert($0.bounds, to: clip).intersects(clip.bounds) }.map(\.row)
        }

        try await settle(500)
        app.study.readingPlaces["c22"].row = "para-ir-alem"
        navigator.go(.chapter("c22"))
        try await settle(2500)
        try await roll(600, until: atEnd)
        try await settle(300)
        for size in [narrow, wide, narrow, wide, narrow, wide] {
            resize(size)
            try await settle(1500)
            #expect(try onScreen().contains("c22-10#0"), "the end of the chapter left the screen at \(size.width)")
            #expect(["c22-10#0", "para-ir-alem"].contains(app.study.readingPlaces["c22"].row))
        }
        let example = "c22-x3"
        if byJumping {
            navigator.go(.chapter("c22"), anchor: "top")
            try await settle(1500)
            navigator.go(.chapter("c22"), anchor: example)
            try await settle(2500)
        } else {
            try await roll(-600) { $0.contentView.bounds.minY <= -$0.contentInsets.top }
            try await settle(500)
            try await roll(60) { _ in app.study.readingPlaces["c22"].row == example }
            try await settle(500)
        }
        #expect(app.study.readingPlaces["c22"].row == example)
        for (size, pushed) in [(narrow, false), (wide, false), (narrow, true), (wide, true)] {
            resize(size)
            if pushed {
                // What SwiftUI does on its own when the height estimate changes: a different
                // distance from the top.
                try await Task.sleep(for: .milliseconds(30))
                let view = try scroll()
                view.contentView.scroll(to: NSPoint(x: 0, y: (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height))
                view.reflectScrolledClipView(view.contentView)
            }
            try await settle(2500)
            #expect(app.study.readingPlaces["c22"].row == example)
            #expect(try onScreen().contains(example), "the reading moved off the example at \(size.width)")
        }
    }

    /// Jumping to an exercise right after opening the chapter: SwiftUI doesn't report that it
    /// became visible, and the saved line was another one. The first width change took the page to
    /// it.
    @Test(.timeLimit(.minutes(2))) func aJumpIntoAFreshChapterKeepsItsPlace() async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let navigator = SQLUI.Navigator(start: .chapter("c02"), goReplacesAnchor: true)
        let page = SQLPage().environment(app).environment(navigator).environment(\.appLanguage, .pt)
        let window = OffscreenWindow(NSSize(width: 900, height: 700), styleMask: .borderless)
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 900, height: 700))
        window.orderBack(nil)
        defer { window.close() }
        func settle(_ milliseconds: Int) async throws {
            for _ in 0..<(milliseconds / 50) {
                try await Task.sleep(for: .milliseconds(50))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }

        for exercise in ["c04-e13", "c04-e5", "c09-e13"] {
            let chapter = String(exercise.prefix(3))
            navigator.go(.chapter("c02"))
            try await settle(500)
            navigator.go(.chapter(chapter))
            navigator.go(.chapter(chapter), anchor: exercise)
            try await settle(2500)
            #expect(app.study.readingPlaces[chapter].row == exercise)
        }
    }

    @Observable final class Letter { var scale: CGFloat = 1; var language = AppLanguage.pt }

    private struct Scaled<Page: View>: View {
        let letter: Letter
        let page: Page
        var body: some View { page.environment(\.textScale, letter.scale).environment(\.appLanguage, letter.language) }
    }

    /// Enlarging the text in the middle of a reading led to another section, and so did a narrow
    /// window: the distance from the top stayed, and the text grew. The line at the top is the same
    /// after each change, and a jump still holds.
    @Test(.timeLimit(.minutes(6)), arguments: ["parsers", "biblioteca", "code", "pieces", "sql"])
    func theLetterAndTheWindowKeepTheLine(_ kind: String) async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let page: AnyView, sections: [String], open: (String) -> Void, keep: Any, translate: (AppLanguage) -> Void
        switch kind {
        case "parsers", "biblioteca":
            let app = try ParsersUI.CourseModel(language: .pt, launch: launch, study: .none(.parsers))
            let chapter = try #require(app.guide.chapters.first { $0.headings.count > 3 })
            let route: ParsersUI.Route = kind == "parsers" ? .chapter(chapter.id) : .library
            let navigator = ParsersUI.Navigator(start: route)
            page = AnyView(ParsersPage().environment(navigator).environment(app))
            sections = kind == "parsers" ? chapter.headings.map(\.anchor) : LibraryPage.Section.allCases.map(\.rawValue)
            open = { navigator.go(route, anchor: $0) }
            keep = app
            translate = app.setLanguage
        case "code":
            let app = try CodeUI.CourseModel(spec: .go, language: .pt, route: nil, launch: launch, study: .none(.go))
            let chapter = try #require(app.course.chapters.first { CourseSection.markdown($0.text).count > 3 })
            app.route = .chapter(chapter.id)
            page = AnyView(CodePage().environment(app).environment(\.codeLanguage, app.engine))
            sections = CourseSection.markdown(chapter.text).map(\.jump)
            open = { app.readingJump = $0 }
            keep = app
            translate = app.setLanguage
        case "pieces":
            let app = try LabPiecesTests.withSolutions { try TCPUI.CourseModel(language: .pt, route: "network", launch: $0, study: .none(.tcp)) }
            // A long one: the test scrolls well past the third section.
            let reading = try #require(app.readings.first { CourseSection.markdown($0.text).count > 3 })
            app.openReading(reading.id)
            page = AnyView(PiecePage(app: app).environment(app).environment(\.courseFigures, TCPFigures.all).environment(app.lab))
            sections = CourseSection.markdown(reading.text).map(\.jump)
            open = { app.readingJump = $0 }
            keep = app
            translate = app.setLanguage
        default:
            let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
            let navigator = SQLUI.Navigator(start: .chapter("c14"), goReplacesAnchor: true)
            page = AnyView(SQLPage().environment(app).environment(navigator))
            sections = try #require(app.guide.chapter(id: "c14")).sections.map(\.id)
            open = { navigator.go(.chapter("c14"), anchor: $0) }
            keep = app
            translate = app.setLanguage
        }
        defer { withExtendedLifetime(keep) {} }
        let letter = Letter(), wide = NSSize(width: 1000, height: 760), narrow = NSSize(width: 620, height: 640)
        let window = OffscreenWindow(wide, styleMask: .borderless)
        window.contentView = NSHostingView(rootView: Scaled(letter: letter, page: page.frame(maxWidth: .infinity, maxHeight: .infinity).measuresPane()))
        window.setContentSize(wide)
        window.orderBack(nil)
        defer { window.close() }
        func settle(_ milliseconds: Int = 1500) async throws {
            for _ in 0..<(milliseconds / 50) {
                try await Task.sleep(for: .milliseconds(50))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        func scroll() throws -> NSScrollView {
            let content = try #require(window.contentView)
            return try #require(scrolls(content).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        }
        /// The line at the top of the screen, measured on the AppKit views.
        func top() throws -> String {
            func markers(_ view: NSView) -> [LearnUI.RowMarker.Marker] { ((view as? LearnUI.RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers) }
            let clip = try scroll().contentView
            let edge = clip.bounds.minY + clip.contentInsets.top + 1
            let rows = markers(clip).filter { !$0.isHiddenOrHasHiddenAncestor && $0.bounds.height > 0 }.map { ($0.row, $0.convert($0.bounds, to: clip)) }
            return try #require(rows.filter { $0.1.maxY > edge }.min { ($0.1.minY.rounded(), $0.0) < ($1.1.minY.rounded(), $1.0) }).0
        }
        func change(_ what: String, to row: String, _ act: () -> Void) async throws {
            act()
            try await settle()
            let now = try top()
            #expect(now == row, "\(what): \(now) is at the top, and it was \(row)")
        }

        try await settle()
        open(sections[2])
        try await settle(2500)
        let section = try top()
        try await change("letra a 1,5 depois do salto", to: section) { letter.scale = 1.5 }
        try await change("letra a 1", to: section) { letter.scale = 1 }

        // Farther down, in the middle of a paragraph or a figure.
        let view = try scroll()
        view.contentView.scroll(to: NSPoint(x: 0, y: view.contentView.bounds.minY + 1130))
        view.reflectScrolledClipView(view.contentView)
        try await settle(600)
        let line = try top()
        #expect(line != section)
        for scale in [1.1, 1.3, 1.5, 2, 1] as [CGFloat] {
            try await change("letra a \(scale)", to: line) { letter.scale = scale }
        }
        try await change("janela estreita", to: line) { window.setContentSize(narrow) }
        try await change("letra a 2 na janela estreita", to: line) { letter.scale = 2 }
        try await change("letra a 1 e janela larga", to: line) { letter.scale = 1; window.setContentSize(wide) }
        // Five ⌘+ in a row, without waiting for the page to settle.
        for scale in [1.1, 1.2, 1.3, 1.5, 2] as [CGFloat] {
            letter.scale = scale
            try await settle(100)
        }
        try await change("cinco toques seguidos", to: line) {}

        letter.scale = 1
        // In another language the page is the same, with different text.
        for language in [AppLanguage.en, .pt] {
            try await change("em \(language.rawValue)", to: line) { translate(language); letter.language = language }
        }

        // The jump beats whatever was holding the page.
        open(sections[2])
        try await settle(2500)
        #expect(try top() == section, "the jump did not reach the section")
    }

    /// `open` opens the first or second chapter, at a section or not.
    private func check(_ page: some View, sections: [String], open: (Int, String?) -> Void) async throws {
        let window = OffscreenWindow(NSSize(width: 900, height: 700), styleMask: .borderless)
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 900, height: 700))
        window.orderBack(nil)
        defer { window.close() }

        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        func scroll() throws -> NSScrollView {
            let content = try #require(window.contentView)
            return try #require(scrolls(content).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        }
        func y() throws -> CGFloat { try scroll().contentView.bounds.minY }
        func move(to y: CGFloat) throws {
            let view = try scroll()
            view.contentView.scroll(to: NSPoint(x: 0, y: y))
            view.reflectScrolledClipView(view.contentView)
        }
        func settle(_ milliseconds: Int = 1200) async throws {
            for _ in 0..<(milliseconds / 50) {
                try await Task.sleep(for: .milliseconds(50))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }

        try await settle()
        try move(to: 900)
        try await settle(300)
        let section = sections[2]
        open(1, section)
        try await settle()
        let target = try y()
        #expect(target > 100, "opened at the requested section together with the chapter")

        open(0, nil)
        try await settle()
        #expect(abs(try y() - 900) < 2, "went back to the reading point")
        try move(to: 1000)
        window.setContentSize(NSSize(width: 900, height: 660))
        try await settle(400)
        #expect(abs(try y() - 1000) < 2, "does not go back to where it opened")

        open(1, sections[1])
        try await settle()
        #expect(try y() < target)
        open(1, section)
        try await settle()
        #expect(abs(try y() - target) < 2, "the table of contents leads to the same section")
        try move(to: target - 150)
        try await settle(300)
        window.setContentSize(NSSize(width: 900, height: 700))
        try await settle(400)
        #expect(abs(try y() - target + 150) < 2, "a relayout does not send the page back to the section")
    }
}

private struct ParsersPage: View {
    @Environment(ParsersUI.Navigator.self) private var navigator
    @Environment(ParsersUI.CourseModel.self) private var app

    var body: some View {
        if case .chapter(let id) = navigator.route, let chapter = app.guide.chapter(id: id) {
            ParsersUI.ChapterView(chapter: chapter).id(id)
        } else if navigator.route == .library {
            LibraryView()
        }
    }
}

private struct CodePage: View {
    @Environment(CodeUI.CourseModel.self) private var app

    var body: some View {
        if let chapter = app.currentChapter { CodeUI.ChapterView(chapter: chapter).id(chapter.id) }
    }
}

private struct PiecePage: View {
    let app: TCPUI.CourseModel

    var body: some View {
        if case .reading(let id) = app.route, let reading = app.parts.flatMap(\.readings).first(where: { $0.id == id }) {
            ReadingView(reading: reading, course: app).id(id)
        }
    }
}

private struct SQLPage: View {
    @Environment(SQLUI.Navigator.self) private var navigator
    var body: some View { SQLUI.DetailView(route: navigator.route) }
}
