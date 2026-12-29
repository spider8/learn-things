import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing

/// A barra de menus lê o curso aberto, e não o foco da janela: o menu Exercício e o ⌘] têm de estar
/// certos sem tela nenhuma montada, e seguir a rota assim que ela muda.
@MainActor @Suite(.serialized) struct CourseMenusTests {
    static func host(_ index: Int) -> any CourseHost {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let entry = CoursePlacesTests.courses[index].entry
        return entry.open(.pt, "welcome", launch, .none(entry.id))
    }

    static func press(_ shortcut: KeyboardShortcut, in host: any CourseHost) {
        host.screenMenu?.items.first { $0.shortcut == shortcut && $0.enabled }?.action()
    }

    @Test(arguments: 0..<CoursePlacesTests.courses.count)
    func theArrowKeysLeaveFromTheOpenPage(_ index: Int) throws {
        let host = Self.host(index)
        defer { withExtendedLifetime(host) {} }
        host.open(route: "welcome", anchor: nil)
        #expect(host.screenMenu == nil, "\(host.course): a Visão geral não tem exercício")

        let isPage: (String) -> Bool = { $0.hasPrefix("chapter:") || $0.hasPrefix("reading:") }
        let isExercise: (String) -> Bool = { $0.hasPrefix("exercise:") || $0.hasPrefix("checkpoint:") }
        let routes = CoursePlacesTests.courses[index].entry.places(.pt).map(\.route)
        let pages = routes.filter(isPage), exercises = routes.filter(isExercise)
        // Quatro páginas longe umas das outras, duas vezes cada: o ⌘] não pode lembrar a anterior.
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
            // O item da tela de antes, apertado agora, faz o que o de agora faz.
            host.open(route: next, anchor: nil)
            let old = try #require(menu.items.first { $0.shortcut == .previous })
            host.screenMenu?.current(old)?.action()
            #expect(host.location == route, "\(host.course): o item guardado de \(route)")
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

    /// Um valor de foco só chega à barra de menus com o app na frente.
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
