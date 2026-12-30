import AppKit
import LearnCore
import SwiftUI
import Testing
@testable import LearnUI
@testable import SQLUI

/// A linha da leitura fica no lugar em cada quadro, e não só no fim, com a tela inteira do curso: fechar o painel ou a
/// barra lateral, alargar a janela aos poucos, mudar a letra e trocar o idioma. A página ia parar noutra seção, ou
/// passava por outra antes de voltar.
@MainActor @Suite(.serialized) struct PlaceTests {
    @Observable final class Shown { var scale: CGFloat = 1; var language = AppLanguage.en }

    private struct Root: View {
        let content: AnyView
        let shown: Shown
        let settings: UserDefaults

        var body: some View {
            content
                .defaultAppStorage(settings)
                .environment(\.textScale, shown.scale)
                .environment(\.appLanguage, shown.language)
                .environment(\.locale, shown.language.locale)
        }
    }

    struct Line { var row: String; var y: CGFloat; var height: CGFloat }
    struct Frame { var line: Line; var top: String; var passed: Set<String> }

    @MainActor final class Stage {
        let host: any CourseHost
        let shown = Shown()
        let window: NSWindow
        private let suite = "lugar-\(UUID().uuidString)"
        private let settings: UserDefaults
        private var observer: CFRunLoopObserver?
        /// O que cada quadro mostrou da linha seguida.
        private(set) var frames: [Frame] = []
        private var followed: String?

        init(_ entry: CourseEntry) {
            var launch = LaunchOptions(defaults: UserDefaults())
            launch.test = "nenhum"
            host = entry.open(.en, nil, launch, .none(entry.id))
            settings = UserDefaults(suiteName: suite)!
            settings.set(true, forKey: SettingsKey.showInspector)
            let root = (host as? SQLHost).map { AnyView(SQLUI.ContentView().environment($0.navigator).environment($0.app)) } ?? host.makeRoot()
            window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1060, height: 732), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: Root(content: root, shown: shown, settings: settings))
            window.setContentSize(NSSize(width: 1060, height: 732))
            window.orderBack(nil)
            // Depois da entrega do Core Animation, que é na volta 2.000.000 do mesmo aviso: cada chamada é um quadro.
            observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 3_000_000) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    guard let self, let followed = self.followed, let line = self.rows.first(where: { $0.row == followed }) else { return }
                    self.frames.append(Frame(line: line, top: self.top?.row ?? "", passed: ReadingPlace.Open.shared.place?.passed ?? []))
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }

        func close() {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            settings.removePersistentDomain(forName: suite)
            window.contentView = nil
            window.close()
        }

        func settle(_ milliseconds: Int) async throws {
            for _ in 0..<(milliseconds / 16) {
                try await Task.sleep(for: .milliseconds(16))
                window.contentView?.layoutSubtreeIfNeeded()
            }
        }

        private func markers(_ view: NSView) -> [RowMarker.Marker] { ((view as? RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers) }
        private func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }

        var page: NSScrollView? { window.contentView.flatMap { scrolls($0).filter { !markers($0).isEmpty }.first } }
        var pageHeight: CGFloat { page?.documentView?.frame.height ?? 0 }

        /// Medidas nas vistas do AppKit, sem passar pelo que o app diz que leu.
        var rows: [Line] {
            guard let page else { return [] }
            let clip = page.contentView
            return markers(clip).filter { !$0.isHiddenOrHasHiddenAncestor && $0.bounds.height > 0 }.map {
                let frame = $0.convert($0.bounds, to: clip)
                return Line(row: $0.row, y: frame.minY - clip.bounds.minY - clip.contentInsets.top, height: frame.height)
            }
        }

        var top: Line? { rows.filter { $0.y + $0.height > 1 }.min { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) } }

        func scroll(to y: CGFloat) {
            guard let page else { return }
            page.contentView.scroll(to: NSPoint(x: 0, y: y))
            page.reflectScrolledClipView(page.contentView)
        }

        func scroll(by step: CGFloat) { scroll(to: (page?.contentView.bounds.minY ?? 0) + step) }

        func follow(_ row: String?) {
            followed = row
            frames = []
        }

        /// A coluna da barra lateral ou a do painel. Fechada aqui sem animação: com a janela fora da tela, a animação do
        /// `NSSplitViewItem` não anda.
        func item(_ behavior: NSSplitViewItem.Behavior) -> NSSplitViewItem? {
            func all(_ view: NSView) -> [NSSplitViewController] {
                (((view as? NSSplitView)?.delegate as? NSSplitViewController).map { [$0] } ?? []) + view.subviews.flatMap(all)
            }
            return window.contentView.map(all)?.flatMap(\.splitViewItems).first { $0.behavior == behavior }
        }
    }

    /// Onde a linha tem de estar: a mesma altura ou, de um texto que já tinha passado em parte, a mesma fração dele.
    private func off(_ now: Line, from before: Line) -> CGFloat {
        let wanted = before.y >= 0 ? before.y : before.y * now.height / before.height
        return min(abs(now.y - wanted), abs(now.y - before.y))
    }

    @Test(.timeLimit(.minutes(20)), arguments: ScreenTests.ids) func theLineStaysInEveryFrame(_ course: String) async throws {
        let entry = ScreenTests.courses.first { $0.id.rawValue == course }!
        let stage = Stage(entry)
        defer { stage.close() }
        let only = ProcessInfo.processInfo.environment["ROUTE"]?.split(separator: ",").map(String.init)
        let routes = entry.places(.en).map(\.route).filter { $0.hasPrefix("chapter:") || $0.hasPrefix("reading:") }
        for route in only ?? [routes[routes.count / 4], routes[routes.count / 2], routes[routes.count * 3 / 4]] {
            stage.host.open(route: route, anchor: nil)
            try await stage.settle(1000)
            for part in [0.3, 0.6] {
                stage.scroll(to: stage.pageHeight * part)
                try await stage.settle(500)
                let line = try #require(stage.top)
                func change(_ what: String, _ wait: Int = 600, _ act: () async throws -> Void) async throws {
                    stage.follow(line.row)
                    try await act()
                    try await stage.settle(wait)
                    let last = try #require(stage.frames.last, "\(route), \(what): a linha \(line.row) sumiu")
                    #expect(off(last.line, from: line) < 2, "\(route), \(what): \(line.row) estava em \(line.y) e parou em \(last.line.y)")
                    // A pilha preguiçosa leva algumas passadas; as outras páginas, nenhuma.
                    if course != "sql" {
                        let far = stage.frames.map { off($0.line, from: line) }.max() ?? 0
                        #expect(far < 2, "\(route), \(what): \(line.row) passou a \(far) pontos do lugar, com \(stage.frames.map(\.top)) no alto")
                        let blinks = stage.frames.filter { !$0.passed.isSubset(of: last.passed) || $0.passed.count + 1 < last.passed.count }
                        #expect(blinks.isEmpty, "\(route), \(what): o sumário passou por \(blinks.map(\.passed.count)) títulos, e são \(last.passed.count)")
                    }
                    stage.follow(nil)
                }
                for behavior in [NSSplitViewItem.Behavior.inspector, .sidebar] {
                    let item = try #require(stage.item(behavior)), name = behavior == .sidebar ? "a barra lateral" : "o painel"
                    try await change("fechar \(name)") { item.isCollapsed = true }
                    try await change("abrir \(name)") { item.isCollapsed = false }
                }
                try await change("alargar a janela aos poucos") {
                    for width in stride(from: 1060, through: 1360, by: 20) {
                        stage.window.setContentSize(NSSize(width: CGFloat(width), height: 732))
                        try await stage.settle(16)
                    }
                }
                try await change("a janela de volta") { stage.window.setContentSize(NSSize(width: 1060, height: 732)) }
                for scale in [1.1, 1.5, 2, 1] as [CGFloat] { try await change("letra a \(scale)") { stage.shown.scale = scale } }
                if course != "sql" {
                    // Quem rola logo depois do ⌘+ anda a partir da linha certa.
                    stage.shown.scale = 1.2
                    try await stage.settle(16)
                    let start = try #require(stage.rows.first { $0.row == line.row })
                    stage.scroll(by: 120)
                    stage.shown.scale = 1.3
                    try await stage.settle(600)
                    let end = try #require(stage.top)
                    stage.scroll(by: -120)
                    try await stage.settle(300)
                    stage.shown.scale = 1
                    try await stage.settle(600)
                    #expect(off(start, from: line) < 2, "\(route): \(line.row) em \(start.y) logo depois do ⌘+")
                    let back = try #require(stage.rows.first { $0.row == line.row })
                    #expect(end.y + end.height > 0 && abs(back.y - line.y) < 60, "\(route): rolou no meio e \(line.row) voltou em \(back.y), e estava em \(line.y)")
                    stage.scroll(by: back.y - line.y)
                    try await stage.settle(300)
                }
                for language in [AppLanguage.pt, .en] {
                    try await change("em \(language.rawValue)") { stage.host.setLanguage(language); stage.shown.language = language }
                }
            }
        }
    }
}
