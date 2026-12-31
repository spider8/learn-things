import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TestWindows
import Testing
@testable import SQLCore
@testable import SQLUI

/// The course screens in a window out of sight, with the test server behind.
@MainActor final class LiveScreen {
    let app: SQLUI.CourseModel
    let navigator: SQLUI.Navigator
    let window: NSWindow
    private let suite = NSTemporaryDirectory() + "LiveScreenTests-\(UUID().uuidString)"

    /// With `bar`, the window's toolbar covers the top of the page, as in the app: the lazy stack
    /// settles differently.
    init(_ route: Route, size: NSSize = NSSize(width: 1060, height: 732), db: DatabaseService? = nil, bar: Bool = false, motion: Bool = false, language: AppLanguage = .pt) throws {
        // Without this SwiftUI doesn't build the accessibility tree, and the screen has no text to read.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        app = try CourseModel(language: language, launchTest: "nenhum", study: .none(.sql), db: db ?? DatabaseService(ready: DatabaseTests.shared, language: language))
        navigator = Navigator(start: route, goReplacesAnchor: true)
        window = OffscreenWindow(size, styleMask: bar ? [.titled, .resizable, .fullSizeContentView] : [.titled, .resizable])
        let host = NSHostingView(rootView: CourseWindow(SQLHost(app: app, navigator: navigator, startsServer: false)).defaultAppStorage(UserDefaults(suiteName: suite)!)
            .environment(\.appLanguage, language).environment(\.locale, language.locale).environment(\.accessibilityEnabled, true)
            // Out of sight the window doesn't get the frames of an animation, and animated
            // scrolling doesn't move.
            .environment(\._accessibilityReduceMotion, !motion))
        if bar { host.sceneBridgingOptions = [.toolbars, .title] }
        window.contentView = host
        window.setContentSize(size)
        window.orderBack(nil)
    }

    func close() {
        window.close()
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func wait(_ seconds: Double, until done: () -> Bool = { false }) async throws {
        for _ in 0..<Int(seconds * 20) where !done() {
            try await Task.sleep(for: .milliseconds(50))
            window.contentView?.layoutSubtreeIfNeeded()
        }
    }

    /// What is written on screen, from top to bottom.
    var words: [String] { window.contentView.map(Self.read) ?? [] }

    private static func read(_ node: Any) -> [String] {
        let node = node as AnyObject
        let own = ["accessibilityLabel", "accessibilityValue", "accessibilityTitle"].compactMap { name -> String? in
            guard node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue() else { return nil }
            return (found as? NSAttributedString)?.string ?? found as? String
        }
        return own.filter { !$0.isEmpty } + (node.accessibilityChildren?() ?? []).flatMap(read)
    }

    /// Where a step's number appears, which in the narrow window comes with the session name ("t4, A").
    func frame(of text: String) -> NSRect? {
        func find(_ node: Any) -> NSRect? {
            let node = node as AnyObject
            for name in ["accessibilityLabel", "accessibilityValue"] {
                if node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue(),
                   let said = (found as? NSAttributedString)?.string ?? found as? String, said == text || said.hasPrefix(text + ","), let frame = node.accessibilityFrame?() as NSRect? {
                    return window.convertFromScreen(frame)
                }
            }
            for child in node.accessibilityChildren?() ?? [] { if let frame = find(child) { return frame } }
            return nil
        }
        return window.contentView.flatMap(find)
    }

    func photo(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["FIGURES"], let view = window.contentView,
              let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: picture)
        try picture.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: name + ".png"))
    }
}

extension DatabaseTests {
    /// Coming back to the chapter with the Editor in the middle of a query: the card that runs on
    /// its own gets in line, and says so.
    @MainActor @Test(arguments: ["c18-x1", "c18-x2", "c06-x1"]) func aCardInLineSaysItIsWaiting(_ id: String) async throws {
        let screen = try LiveScreen(.editor)
        defer { screen.close() }
        let blocks = screen.app.guide.chapters.flatMap(\.sections).flatMap(\.blocks)
        let example = try #require(blocks.lazy.compactMap { if case .example(let e) = $0, e.id == id { e } else { nil } }.first)
        screen.app.progress.setExampleCode(id, "UPDATE accounts SET balance = 3;", original: example.sql)
        defer { screen.app.progress.setExampleCode(id, example.sql, original: example.sql) }
        try await screen.wait(1)
        let busy = Task { try await screen.app.db.run(QueryTicket(), in: .editor) { c in try c.execNow("SELECT pg_sleep(8)") } }
        try await screen.wait(0.5)
        screen.navigator.go(.chapter(String(id.prefix(3))), anchor: id)
        try await screen.wait(4)
        try screen.photo("espera-\(id)")
        #expect(screen.words.contains("aguardando outra consulta") && screen.words.contains("Interromper"), "\(id): \(screen.words)")
        _ = try await busy.value
    }

    /// The same through the sidebar, with the page reopened on the line where it was left: the card
    /// itself. A line above changed height right after being drawn, and what the card changed in
    /// that pass didn't reach the screen. Without `screen.wait`, which forces drawing on every
    /// turn: with it the two changes don't land in the same pass.
    @MainActor @Test(arguments: ["c18-x1", "c06-x1"]) func aCardAtTheTopOfTheSavedPageSaysItIsWaiting(_ id: String) async throws {
        let chapter = String(id.prefix(3))
        let screen = try LiveScreen(.editor, size: NSSize(width: 1160, height: 760), bar: true)
        defer { screen.close() }
        screen.navigator.go(.chapter(chapter), anchor: id)
        try await Task.sleep(for: .seconds(3))
        for turn in 1...3 {
            #expect(screen.app.study.readingPlaces[chapter].row == id)
            screen.navigator.go(.editor)
            try await Task.sleep(for: .seconds(1))
            let ticket = QueryTicket()
            let busy = Task { try? await screen.app.db.run(ticket, in: .editor) { c in _ = try c.execNow("SELECT pg_sleep(20)") } }
            try await Task.sleep(for: .seconds(0.5))
            screen.navigator.go(.chapter(chapter))
            try await Task.sleep(for: .seconds(3))
            try screen.photo("volta-\(id)")
            #expect(screen.words.contains("aguardando outra consulta") && screen.words.contains("Interromper"), "\(id), volta \(turn): \(screen.words)")
            screen.app.db.cancel(ticket)
            _ = await busy.value
            try await Task.sleep(for: .seconds(1))
        }
    }

    /// The example above runs on its own while the page opens, and its result can't push what the
    /// learner was reading, not even for a frame: the stack and the `ScrollPosition` both
    /// compensated for the same growth, and the page jumped twice as far and came back. Until the
    /// line reaches its place, the page doesn't appear.
    @MainActor @Test(arguments: ["alter-table-cost", "percentile-position"]) func theExampleAboveTheSavedRowDoesNotPushIt(_ id: String) async throws {
        let screen = try LiveScreen(.overview, size: NSSize(width: 1440, height: 900), bar: true, motion: true)
        defer { screen.close() }
        func holds(_ row: ReaderRow) -> Bool { if case .block(.drawing(let drawn, _, _), _) = row.content { drawn == id } else { false } }
        let chapter = try #require(screen.app.guide.chapters.first { ReaderRow.rows(of: $0).contains(where: holds) })
        let row = try #require(ReaderRow.rows(of: chapter).first(where: holds))
        for turn in 1...3 {
            screen.navigator.go(.chapter(chapter.id == "c06" ? "c05" : "c06"))
            try await Task.sleep(for: .seconds(1.5))
            screen.app.study.readingPlaces[chapter.id].row = row.id
            var tops: [CGFloat] = []
            let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 3_000_000) { _, _ in
                MainActor.assumeIsolated {
                    guard let view = screen.window.contentView else { return }
                    let marker = Self.markers(view).last { $0.row == row.id && !$0.isHiddenOrHasHiddenAncestor }
                    guard marker.map(Self.isDrawn) ?? true else { return }
                    let top = marker.map { (view.bounds.height - $0.convert($0.bounds, to: nil).maxY).rounded() } ?? .infinity
                    if tops.last != top { tops.append(top) }
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
            screen.navigator.go(.chapter(chapter.id))
            try await Task.sleep(for: .seconds(3))
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            // While it is still the other chapter's page, the line doesn't exist.
            let seen = tops.drop { $0 == .infinity }
            #expect(!seen.isEmpty && seen.allSatisfy { 0..<80 ~= $0 }, "turn \(turn): the figure went through \(tops)")
        }
    }

    @MainActor private static func isDrawn(_ view: NSView) -> Bool {
        sequence(first: view, next: \.superview).allSatisfy { $0.alphaValue > 0 && ($0.layer?.opacity ?? 1) > 0 }
    }

    @MainActor private static func markers(_ view: NSView) -> [RowMarker.Marker] { ((view as? RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers) }

    /// From the fourth step on, in the minimum window, the scenario ran below the edge.
    @MainActor @Test func theScenarioKeepsTheCurrentStepInView() async throws {
        let screen = try LiveScreen(.concurrency)
        defer { screen.close() }
        let lab = screen.app.concurrencyLab
        try await screen.wait(1)
        let title = { try #require(screen.frame(of: lab.scenario.title), "o título não está na tela").minY }
        let start = try title()
        while lab.cursor < lab.entries.count {
            lab.step()
            try await screen.wait(10) { lab.canStep || lab.isFinished }
            try await screen.wait(0.8)
            let step = try #require(screen.frame(of: "t\(lab.cursor)"), "step t\(lab.cursor) is not on screen")
            // The bottom bar covers the last 50 pt; the title bar, the first ones.
            let place = "t\(lab.cursor) em \(step)"
            #expect(step.minY > 50 && step.maxY < 690, "\(place)")
        }
        try screen.photo("concorrencia-fim")
        #expect(lab.cursor > 5)
        #expect(try title() > start + 20, "the page did not scroll, and the rest proves nothing")
        lab.reset()
        try await screen.wait(1)
        #expect(try abs(title() - start) < 2, "Start over did not go back to the start")
        // Another scenario, with the page at the end again.
        let scroll = try #require(screen.window.contentView.flatMap(Self.pageScroll))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 400))
        try await screen.wait(0.3)
        #expect(try title() > start + 20)
        lab.scenario = try #require(lab.scenarios.last { $0 != lab.scenario })
        try await screen.wait(1)
        #expect(try abs(title() - start) < 2, "another script did not open at the start")
        await lab.finish()
        try Self.shared.reset()
    }

    /// The widest scroll view in the window is the screen's.
    @MainActor private static func pageScroll(_ view: NSView) -> NSScrollView? {
        func all(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all) }
        return all(view).max { $0.frame.width < $1.frame.width }
    }

    /// A footer strip that doesn't know its own height pushes the whole screen out of the window.
    @MainActor @Test(arguments: [NSSize(width: 800, height: 700), NSSize(width: 1440, height: 900)]) func theFooterNoticesFitTheWindow(_ size: NSSize) async throws {
        func check(_ name: String, _ button: String, db: DatabaseService) async throws {
            let screen = try LiveScreen(.editor, size: size, db: db)
            defer { screen.close() }
            try await screen.wait(1.5)
            try screen.photo("faixa-\(name)-\(Int(size.width))")
            #expect(screen.words.contains(button))
            // Here the window grows to the screen's minimum height; in the app it doesn't grow, and
            // the screen spills out on both sides.
            let height = screen.window.contentLayoutRect.height
            #expect(height == size.height, "\(name): the screen asks for \(height) pt in a window of \(size.height)")
        }
        for rescue in [StoreDatabase.Rescue.settings, .loginTrigger, .store] {
            let db = DatabaseService(ready: Self.shared, language: .pt)
            db.rescue = rescue
            try await check("\(rescue)", "Fechar", db: db)
        }
        let reason = String(repeating: "FATAL: o arquivo de configuração contém erros. ", count: 20)
        let broken = DatabaseService(info: Self.shared.info, language: .pt) { throw PostgresServer.Failure.command("pg_ctl start", reason) }
        await broken.start()
        try await check("falha", "Tentar de novo", db: broken)
    }

    /// With the rows arriving in chunks, the tag comes in the last one, and History said "no statements".
    @Test(arguments: [(6, "SELECT 6"), (1000, "SELECT 1000"), (2500, "SELECT 2500"), (0, "SELECT 0")])
    func aSelectKeepsItsTag(_ rows: Int, _ tag: String) async throws {
        let c = try Self.shared.connect("teste")
        let result = try await c.exec("SELECT * FROM generate_series(1, \(rows))")
        #expect(result.command == tag && result.affected == rows && result.rows.count == rows)
    }

    /// An ALTER ROLE in free mode applies to the whole server, as in the Editor, and only the Editor said so.
    @MainActor @Test func theFreeModeSaysWhatChangedOnTheServer() async throws {
        let lab = try ConcurrencyLab(language: .pt, content: ConcurrencyContent.load(from: ResourceLocator.content(.pt)))
        lab.bind(DatabaseService(ready: Self.shared, language: .pt))
        lab.mode = .free
        func run(_ side: ConcurrencySide, _ sql: String) async throws -> Set<ServerState.Kind> {
            lab.run(side, sql)
            for _ in 0..<400 where lab.isBusy(side) { try await Task.sleep(for: .milliseconds(25)) }
            try await Task.sleep(for: .milliseconds(400))
            return try #require(lab.entries.last).serverChanges
        }
        #expect(try await run(.a, "SELECT 1;") == [])
        #expect(try await run(.a, "CREATE ROLE estagio;") == [.role])
        #expect(try await run(.b, "ALTER SYSTEM SET work_mem = '8MB';") == [.setting])
        // In a transaction, others only see it at COMMIT.
        #expect(try await run(.a, "BEGIN;") == [])
        #expect(try await run(.a, "ALTER ROLE estagio LOGIN;") == [])
        #expect(try await run(.b, "SELECT 1;") == [])
        #expect(try await run(.a, "COMMIT;") == [.role])
        await lab.finish()
        try Self.shared.reset()
    }

    /// Verificar runs on a copy, which takes away what the answer changed on the server: there is
    /// nothing to restore.
    @MainActor @Test func aCheckedAnswerSaysItRanOnACopy() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.id == "c27-e1" })
        let db = DatabaseService(ready: Self.shared, language: .pt), path = Self.searchPath(forChapter: "c27")
        func checked(_ code: String) async throws -> ScriptRun {
            try #require(try await db.grade { c in try GuideGrader.check(c, exercise, code: code, searchPath: path, language: .pt) }.user)
        }
        let raw = try await checked("ALTER SYSTEM SET work_mem = '8MB';\n" + exercise.solution)
        #expect(raw.mode == .raw && raw.inCopy && raw.serverChanges.contains(.setting))
        let undone = try await checked(exercise.solution)
        #expect(undone.mode == .rollback && !undone.inCopy && undone.serverChanges.isEmpty)
        await db.resetStore()
    }
}
