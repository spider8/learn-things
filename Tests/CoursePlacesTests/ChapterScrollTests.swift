import AppKit
import LearnCore
import LearnUI
import ParsersCore
import SwiftUI
import Testing
@testable import CodeUI
@testable import GoUI
@testable import ParsersUI
@testable import PieceUI
@testable import SQLUI
@testable import TCPUI

/// A rolagem de um capítulo nas telas de verdade: volta ao ponto de leitura, abre na seção pedida e
/// não é puxada de volta à seção depois que o aluno rola.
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

    /// A pilha preguiçosa estima a altura do capítulo, e a estimativa pode encolher para menos do que a página já
    /// rolou: a coluna ficava em branco. A página volta à linha que estava à vista.
    @Test(.timeLimit(.minutes(2))) func aSQLPagePastTheEndComesBack() async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let chapter = try #require(app.guide.chapter(id: "c22"))
        let page = SQLUI.ChapterView(chapter: chapter, language: .pt, places: app.study.readingPlaces, anchor: "c22-x3")
            .environment(app).environment(SQLUI.Navigator(start: .chapter("c22"))).environment(\.appLanguage, .pt)
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 890, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 890, height: 800))
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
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

    /// Ir ao fim do capítulo, mudar a largura três vezes, voltar e encolher a janela: a leitura saltava para o fim. A
    /// tela inteira do curso, com a barra lateral e o painel.
    @Test(.timeLimit(.minutes(9)), arguments: [false, true]) func aVisitToTheEndDoesNotPullThePageBack(_ byJumping: Bool) async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let navigator = SQLUI.Navigator(start: .chapter("c20"), goReplacesAnchor: true)
        let suite = "ChapterScrollTests-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        let page = SQLUI.ContentView().defaultAppStorage(settings).environment(app).environment(navigator).environment(\.appLanguage, .pt)
        let wide = NSSize(width: 1440, height: 900), narrow = NSSize(width: 1060, height: 732)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -6000, y: 0), size: wide), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: page)
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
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
        /// Aos poucos, como quem lê. Um evento de roda não serve: com a tela do Mac apagada, a página não anda.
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
        /// As linhas na tela, pelas vistas que o AppKit mostra, sem passar pelo que o app diz que leu.
        func onScreen() throws -> [String] {
            func markers(_ view: NSView) -> [SQLUI.RowMarker.Marker] { ((view as? SQLUI.RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers) }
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
            #expect(try onScreen().contains("c22-10#0"), "o fim do capítulo saiu da tela em \(size.width)")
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
                // O que o SwiftUI faz por conta própria quando a estimativa da altura muda: outra distância do topo.
                try await Task.sleep(for: .milliseconds(30))
                let view = try scroll()
                view.contentView.scroll(to: NSPoint(x: 0, y: (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height))
                view.reflectScrolledClipView(view.contentView)
            }
            try await settle(2500)
            #expect(app.study.readingPlaces["c22"].row == example)
            #expect(try onScreen().contains(example), "a leitura saiu do exemplo em \(size.width)")
        }
    }

    /// Saltar para um exercício logo depois de abrir o capítulo: o SwiftUI não avisa que ele ficou visível, e a linha
    /// guardada era outra. A primeira mudança de largura levava a página a ela.
    @Test(.timeLimit(.minutes(2))) func aJumpIntoAFreshChapterKeepsItsPlace() async throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let navigator = SQLUI.Navigator(start: .chapter("c02"), goReplacesAnchor: true)
        let page = SQLPage().environment(app).environment(navigator).environment(\.appLanguage, .pt)
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 900, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 900, height: 700))
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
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

    /// `open` abre o primeiro ou o segundo capítulo, numa seção ou não.
    private func check(_ page: some View, sections: [String], open: (Int, String?) -> Void) async throws {
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 900, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: page)
        window.setContentSize(NSSize(width: 900, height: 700))
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }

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
        #expect(target > 100, "abriu na seção pedida junto com o capítulo")

        open(0, nil)
        try await settle()
        #expect(abs(try y() - 900) < 2, "voltou ao ponto de leitura")
        try move(to: 1000)
        window.setContentSize(NSSize(width: 900, height: 660))
        try await settle(400)
        #expect(abs(try y() - 1000) < 2, "não volta ao ponto em que abriu")

        open(1, sections[1])
        try await settle()
        #expect(try y() < target)
        open(1, section)
        try await settle()
        #expect(abs(try y() - target) < 2, "o sumário leva à mesma seção")
        try move(to: target - 150)
        try await settle(300)
        window.setContentSize(NSSize(width: 900, height: 700))
        try await settle(400)
        #expect(abs(try y() - target + 150) < 2, "um relayout não devolve a página à seção")
    }
}

private struct ParsersPage: View {
    @Environment(ParsersUI.Navigator.self) private var navigator
    @Environment(ParsersUI.CourseModel.self) private var app

    var body: some View {
        if case .chapter(let id) = navigator.route, let chapter = app.guide.chapter(id: id) {
            ParsersUI.ChapterView(chapter: chapter, language: app.language).id(id)
        } else if navigator.route == .library {
            LibraryView()
        }
    }
}

private struct CodePage: View {
    @Environment(CodeUI.CourseModel.self) private var app

    var body: some View {
        if let chapter = app.currentChapter { CodeUI.ChapterView(chapter: chapter, language: app.language).id(chapter.id) }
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
