import AppKit
import LearnCore
import SwiftUI
import TestWindows
import Testing
@testable import LearnUI

/// The app window with the buttons `RootView` puts in it, off screen.
@MainActor final class WindowStage {
    @Observable final class Shown {
        var host: (any CourseHost)?
    }

    private struct Root: View {
        let shown: Shown
        let settings: UserDefaults
        let language: AppLanguage

        var body: some View {
            CourseWindow(shown.host) { part in
                if case .screen = part { AnyView(Text(verbatim: "Boas-vindas")) } else { AnyView(EmptyView()) }
            }
            .toolbar {
                if shown.host != nil {
                    ToolbarItem(placement: .primaryAction) { Button {} label: { Label("Nota", systemImage: "bookmark") } }
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    Button {} label: { Label("Voltar", systemImage: "chevron.left") }
                    Button {} label: { Label("Avançar", systemImage: "chevron.right") }
                }
            }
            .defaultAppStorage(settings)
            .environment(\.appLanguage, language)
            .environment(\.accessibilityEnabled, true)
            // Out of sight, an animated scroll doesn't move.
            .environment(\._accessibilityReduceMotion, true)
        }
    }

    let window: NSWindow
    let settings: UserDefaults
    private let shown = Shown()
    private let language: AppLanguage
    private let suite = NSTemporaryDirectory() + "janela-\(UUID().uuidString)"
    private var hosts: [CourseID: any CourseHost] = [:]
    private var observer: CFRunLoopObserver?
    /// Called on every frame, after Core Animation's commit, which is at order 2,000,000 of the
    /// same notification.
    var onFrame: (() -> Void)?

    /// `like`: another window, whose settings this one reads, like the app reopened.
    init(_ width: CGFloat, _ height: CGFloat, panel: Bool = true, language: AppLanguage = .pt, like other: WindowStage? = nil) {
        // Without someone reading the screen, SwiftUI doesn't build the accessibility tree, which
        // is how the tests find the divider.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        self.language = language
        settings = other?.settings ?? UserDefaults(suiteName: suite)!
        settings.set(panel, forKey: SettingsKey.showInspector)
        let size = NSSize(width: width, height: height)
        window = OffscreenWindow(size, styleMask: [.titled, .resizable, .fullSizeContentView])
        window.toolbarStyle = .unified
        // As in the app: with the title showing, the toolbar saves room for it and the buttons drop
        // out sooner.
        window.titleVisibility = .hidden
        let view = NSHostingView(rootView: Root(shown: shown, settings: settings, language: language))
        view.sceneBridgingOptions = [.toolbars, .title]
        window.contentView = view
        window.setContentSize(size)
        window.orderBack(nil)
        observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 3_000_000) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.onFrame?() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }

    func close() {
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
        settings.removePersistentDomain(forName: suite)
        window.close()
    }

    /// The course, opened only once, as the app does.
    func host(_ entry: CourseEntry) -> any CourseHost {
        if let host = hosts[entry.id] { return host }
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let host = entry.open(language, nil, launch, .none(entry.id)).withoutServer
        hosts[entry.id] = host
        return host
    }

    @discardableResult func show(_ entry: CourseEntry, _ route: String? = nil) -> any CourseHost {
        let host = host(entry)
        if let route { host.open(route: route, anchor: nil) }
        shown.host = host
        return host
    }

    /// All courses, the screen without a panel.
    func showHome() { shown.host = nil }

    func settle(_ milliseconds: Int = 400) async throws {
        for _ in 0..<(milliseconds / 20) {
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    func all<T: NSView>(_ type: T.Type, in view: NSView? = nil) -> [T] {
        guard let view = view ?? window.contentView else { return [] }
        return ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { all(type, in: $0) }
    }

    /// The frame's split view: the sidebar, the screen and the panel.
    var columns: [NSSplitViewController] {
        all(NSSplitView.self).compactMap { $0.delegate as? NSSplitViewController }
    }

    /// Off screen the sidebar opens at its minimum width, not at the default one.
    func setSidebar(_ width: CGFloat) {
        columns.first { $0.splitViewItems.contains { $0.behavior == .sidebar } }?.splitView.setPosition(width, ofDividerAt: 0)
    }

    var panel: NSSplitViewItem? { columns.flatMap(\.splitViewItems).first { $0.behavior == .inspector } }

    /// The sidebar's list of chapters and exercises.
    var list: NSOutlineView? { all(NSOutlineView.self).max { $0.numberOfRows < $1.numberOfRows } }

    /// What is written on the list rows that are fully visible.
    var listed: [String] {
        guard let list, let clip = list.enclosingScrollView?.contentView else { return [] }
        let shown = clip.bounds.insetBy(dx: 0, dy: clip.contentInsets.top / 2).offsetBy(dx: 0, dy: clip.contentInsets.top / 2)
        func label(_ node: Any) -> String? {
            let node = node as AnyObject, said = ChapterWalk.text(node, "accessibilityLabel")
            return said.isEmpty ? (node.accessibilityChildren?() ?? []).lazy.compactMap(label).first : said
        }
        return (0..<list.numberOfRows).filter { shown.contains(list.rect(ofRow: $0)) }
            .compactMap { list.rowView(atRow: $0, makeIfNecessary: false).flatMap(label) }
    }

    /// The buttons and the path the toolbar sent to the overflow menu (»).
    var overflow: [String] {
        guard let bar = window.toolbar else { return ["sem barra"] }
        let visible = bar.visibleItems ?? []
        return bar.items.filter { item in item.view != nil && !visible.contains { $0 === item } }.map { $0.label.isEmpty ? "o caminho" : $0.label }
    }

    /// The divider between the editor and the results, by the label VoiceOver reads. Out of sight
    /// SwiftUI doesn't follow the mouse, and the tests move it through the accessibility action.
    var divider: AnyObject? {
        func find(_ node: Any) -> AnyObject? {
            let node = node as AnyObject
            if ChapterWalk.text(node, "accessibilityLabel") == language.t("Divider between the editor and the results", "Divisória entre o editor e os resultados") { return node }
            return (node.accessibilityChildren?() ?? []).lazy.compactMap(find).first
        }
        return window.contentView.flatMap(find)
    }

    /// How much of the length the editor takes up, as VoiceOver says it: "55%".
    var dividerPlace: String? { divider.map { ChapterWalk.text($0, "accessibilityValueDescription") } }

    /// The menu the right button opens there, going up from the clicked view as AppKit does.
    func menu(at point: NSPoint) -> NSMenu? {
        let event = NSEvent.mouseEvent(with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                       context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        var view = window.contentView?.hitTest(point)
        while let here = view {
            if let menu = here.menu(for: event) { return menu }
            view = here.superview
        }
        return nil
    }
}

extension PlaceTests {
    /// What belongs to the window, and therefore has to hold in all ten courses. Inside
    /// `PlaceTests`, so the two don't run at the same time: there is only one `ReadingPlace.Open`
    /// in the process, and one would read the outline of the screen the other opened.
    @Suite(.serialized) @MainActor struct WindowFrameTests {
        static let courses = ScreenTests.courses.filter { ScreenTests.ids.contains($0.id.rawValue) }

        /// Only in Parsers did a right click on the counter open the menu.
        @Test(.timeLimit(.minutes(2)), arguments: AppLanguage.allCases)
        func theProgressCounterResetsFromItsMenu(_ language: AppLanguage) async throws {
            let stage = WindowStage(1240, 800, language: language)
            defer { stage.close() }
            for entry in Self.courses {
                stage.show(entry)
                try await stage.settle()
                // The title, the toolbar and the counter's margin.
                for y in [14.0, 20, 34] {
                    #expect(stage.menu(at: NSPoint(x: 120, y: y))?.items.map(\.title) == [language.t("Reset Progress…", "Zerar o progresso…")], "\(entry.id.rawValue) em \(y)")
                }
            }
        }

        /// At 1160 with the panel, Restore, Show Solution and Open in Playground went to »
        /// depending on the exercise title.
        @Test(.timeLimit(.minutes(5)), arguments: AppLanguage.allCases)
        func theTitleYieldsBeforeTheButtons(_ language: AppLanguage) async throws {
            for (width, panel, sidebar) in [(1160.0, true, Theme.sidebarIdeal), (1160, false, Theme.sidebarIdeal), (800, false, Theme.sidebarMin)] {
                let stage = WindowStage(width, 760, panel: panel, language: language)
                defer { stage.close() }
                for entry in Self.courses {
                    // Of each kind of screen, the one with the longest title.
                    let kinds = Dictionary(grouping: entry.places(language)) { $0.route.prefix { $0 != ":" } }
                    for place in kinds.values.compactMap({ $0.max { $0.title.count < $1.title.count } }).sorted(by: { $0.route < $1.route }) {
                        stage.show(entry, place.route)
                        try await stage.settle(300)
                        stage.setSidebar(sidebar)
                        try await stage.settle(200)
                        #expect(stage.window.frame.width == width && stage.panel?.isCollapsed == !panel, "the window measured is not the one requested")
                        #expect(stage.overflow == [], "\(entry.id.rawValue) \(place.route) a \(Int(width)), painel \(panel), \(language.rawValue)")
                    }
                }
            }
        }

        /// The divider between the editor and the results went back to its place at every exercise
        /// and every course.
        @Test(.timeLimit(.minutes(3))) func theDividerStaysWhereItWasLeft() async throws {
            let stage = WindowStage(1240, 900)
            defer { stage.close() }
            var left: String?
            for entry in Self.courses {
                let routes = entry.places(.pt).map(\.route).filter { $0.hasPrefix("exercise:") || $0.hasPrefix("checkpoint:") }
                for route in [routes[0], routes[1]] {
                    stage.show(entry, route)
                    try await stage.settle(600)
                    let place = try #require(stage.dividerPlace, "\(entry.id.rawValue) \(route) without the common divider")
                    #expect(place.hasSuffix("%"))
                    if let left { #expect(place == left, "\(entry.id.rawValue) \(route)") }
                    guard route == routes[0] else { continue }
                    // Now to one side, now to the other: at the end of the course it doesn't move anymore.
                    _ = entry.id.rawValue.count.isMultiple(of: 2) ? stage.divider?.accessibilityPerformIncrement?() : stage.divider?.accessibilityPerformDecrement?()
                    try await stage.settle(200)
                    left = stage.dividerPlace
                    #expect(left != place, "\(entry.id.rawValue) \(route) did not move")
                }
            }
        }

        /// Switching course showed the list at the top, which scrolled on its own to the open row
        /// half a second later.
        @Test(.timeLimit(.minutes(2))) func theSidebarOpensAtTheOpenRow() async throws {
            let stage = WindowStage(1240, 800)
            defer { stage.close() }
            var open: [CourseID: String] = [:]
            for entry in Self.courses {
                let places = entry.places(.pt).filter { $0.route.hasPrefix("exercise:") || $0.route.hasPrefix("checkpoint:") }
                let place = places[places.count * 3 / 4]
                stage.show(entry, place.route)
                open[entry.id] = place.title
                try await stage.settle(300)
            }
            for entry in Self.courses {
                // From Todos os cursos, so it also holds with a single course (`COURSE=sql`).
                stage.showHome()
                try await stage.settle(100)
                let before = stage.list
                var offsets: [CGFloat] = []
                stage.onFrame = {
                    guard let list = stage.list, list !== before, let clip = list.enclosingScrollView?.contentView else { return }
                    if offsets.last != clip.bounds.minY.rounded() { offsets.append(clip.bounds.minY.rounded()) }
                }
                stage.show(entry)
                try await stage.settle(900)
                stage.onFrame = nil
                #expect(offsets.count == 1, "\(entry.id.rawValue): a lista passou por \(offsets)")
                #expect(stage.listed.contains { $0.contains(open[entry.id]!) }, "\(entry.id.rawValue): \(open[entry.id]!) out of view in \(stage.listed)")
            }
        }

        /// The groups the learner opened came back closed. Only Parsers and SQL have groups.
        @Test(.timeLimit(.minutes(1))) func theOpenGroupsStayOpen() async throws {
            let stage = WindowStage(1240, 800)
            defer { stage.close() }
            for entry in Self.courses where [.parsers, .sql].contains(entry.id) {
                stage.show(entry)
                try await stage.settle()
                let list = try #require(stage.list), few = list.numberOfRows
                for row in (0..<few).reversed() { if let item = list.item(atRow: row), list.isExpandable(item) { list.animator().expandItem(item) } }
                try await stage.settle()
                let many = list.numberOfRows
                #expect(many > few, "\(entry.id.rawValue)")
                stage.showHome()
                try await stage.settle()
                stage.show(entry)
                try await stage.settle()
                #expect(stage.list !== list && stage.list?.numberOfRows == many, "\(entry.id.rawValue): from \(many) rows to \(stage.list?.numberOfRows ?? 0)")
            }
        }

        /// Coming back from Todos os cursos through the menu returned the panel to the default
        /// width. Here the same happens when the switch falls inside an AppKit animation group: the
        /// panel reopens at the ideal width, not at the one it had.
        @Test(.timeLimit(.minutes(1)), arguments: [false, true]) func thePanelKeepsItsWidth(insideAnAnimationGroup: Bool) async throws {
            let stage = WindowStage(1440, 900)
            defer { stage.close() }
            for (entry, width) in zip(Self.courses, [400, 350, 425] as [CGFloat]) {
                stage.show(entry)
                try await stage.settle(600)
                let split = try #require(stage.panel?.viewController.view.enclosingSplit)
                split.setPosition(split.bounds.width - width, ofDividerAt: split.arrangedSubviews.count - 2)
                try await stage.settle()
                #expect(stage.panel?.viewController.view.frame.width == width)
                stage.showHome()
                try await stage.settle(600)
                if insideAnAnimationGroup {
                    NSAnimationContext.beginGrouping()
                    NSAnimationContext.current.allowsImplicitAnimation = true
                }
                stage.show(entry)
                stage.window.contentView?.layoutSubtreeIfNeeded()
                if insideAnAnimationGroup { NSAnimationContext.endGrouping() }
                try await stage.settle(600)
                #expect(stage.panel?.viewController.view.frame.width == width, "\(entry.id.rawValue)")
            }
            let reopened = WindowStage(1440, 900, like: stage)
            defer { reopened.close() }
            reopened.show(Self.courses[0])
            try await reopened.settle(600)
            #expect(reopened.panel?.viewController.view.frame.width == 425, "o app reaberto")
        }
    }
}

private extension NSView {
    var enclosingSplit: NSSplitView? { superview.flatMap { $0 as? NSSplitView ?? $0.enclosingSplit } }
}
