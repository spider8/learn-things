import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing

/// The menu bar reads the open course, not the window's focus: the Exercise menu and ⌘] have to be
/// right with no screen mounted at all, and follow the route as soon as it changes.
@MainActor @Suite(.serialized) struct CourseMenusTests {
    static func host(_ index: Int) -> any CourseHost {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let entry = CoursePlacesTests.courses[index].entry
        return entry.open(.pt, "welcome", launch, .none(entry.id))
    }

    static let noHistory = LibraryActions(open: { _ in })

    static func press(_ direction: CourseSteps.Direction, in host: any CourseHost, library: LibraryActions = noHistory) {
        host.step(direction, library)
    }

    @Test(arguments: 0..<CoursePlacesTests.courses.count)
    func theArrowKeysLeaveFromTheOpenPage(_ index: Int) throws {
        let host = Self.host(index)
        defer { withExtendedLifetime(host) {} }
        host.open(route: "welcome", anchor: nil)
        let start = host.location
        #expect(host.screenMenu == nil, "\(host.course): a Visão geral não tem exercício")

        let isPage: (String) -> Bool = { $0.hasPrefix("chapter:") || $0.hasPrefix("reading:") }
        let isExercise: (String) -> Bool = { $0.hasPrefix("exercise:") || $0.hasPrefix("checkpoint:") }
        // Off the path, ⌘[ goes back in history only in the courses that already did that.
        final class Count { var went = 0 }
        let count = Count()
        let library = LibraryActions(open: { _ in }, back: .init(title: "") { MainActor.assumeIsolated { count.went += 1 } })
        Self.press(.previous, in: host, library: library)
        Self.press(.next, in: host, library: library)
        #expect(count.went == (host.stepsThroughHistory ? 1 : 0))
        #expect(host.location == start, "\(host.course): a seta saiu da Visão geral")

        let routes = CoursePlacesTests.courses[index].entry.places(.pt).map(\.route)
        let pages = routes.filter(isPage), exercises = routes.filter(isExercise)
        // Four pages far from each other, twice each: ⌘] can't remember the previous one.
        for route in [pages[1], exercises[2], pages[pages.count - 2], exercises[1], pages[1]] {
            host.open(route: route, anchor: nil)
            #expect(host.location == route)
            let menu = try #require(host.screenMenu, "\(host.course): \(route) sem menu")
            #expect(menu.items.contains { $0.shortcut == .run } == isExercise(route), "\(host.course): \(route)")
            Self.press(.next, in: host)
            let next = try #require(host.location)
            #expect(next != route, "\(host.course): ⌘] não saiu de \(route)")
            Self.press(.previous, in: host)
            #expect(host.location == route, "\(host.course): ⌘[ depois de ⌘] em \(route)")
            // ⌘[ and ⌘] are two fixed items of the app: a second owner of the key would bring back
            // the old item.
            let menus = [menu] + host.courseMenus(Self.noHistory)
            #expect(!menus.flatMap(\.items).contains { $0.shortcut == .previous || $0.shortcut == .next }, "\(host.course): \(route)")
        }
        // At the ends, the key does nothing.
        for (end, direction) in [(host.path.first, CourseSteps.Direction.previous), (host.path.last, .next)] {
            let end = try #require(end)
            host.open(step: end.key)
            Self.press(direction, in: host)
            #expect(host.location == end.key)
        }
    }

    @Test func anOldMenuItemFindsTheCurrentOne() {
        var ran: [String] = []
        func item(_ title: String, _ shortcut: KeyboardShortcut?, enabled: Bool = true, _ tag: String) -> MenuContent.Item {
            .init(title, shortcut: shortcut, enabled: enabled) { ran.append(tag) }
        }
        let old = MenuContent(title: "Capítulo", items: [item("Próximo", .next, "velho"), item("Solução", nil, "velho")])
        let now = MenuContent(title: "Exercício", items: [item("Testar", .run, "testar"), item("Solução", nil, "solução"), item("Próximo", .next, "novo")])
        for item in old.items { now.current(item)?.action() }
        #expect(ran == ["novo", "solução"])
        let off = MenuContent(title: "Exercício", items: [item("Próximo", .next, enabled: false, "fim")])
        #expect(off.current(old.items[0]) == nil)
    }

    /// A focus value only reaches the menu bar when the app is frontmost.
    @Test func noMenuDependsOnFocus() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for file in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("focusedSceneValue") && !text.contains("@FocusedValue"), "\(file.lastPathComponent)")
        }
    }
}
