import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLUI

/// Trocar o idioma com a leitura aberta dá a mesma tela que abri-la nele. A página não é refeita, para guardar o que o
/// aluno pôs nas figuras: um texto que uma delas guarde num `@State` ficaria no idioma de antes, e é o que isto acusa.
/// As linhas da página também têm de ter os mesmos nomes, ou a leitura não fica no lugar.
@Suite(.serialized) struct LanguageTests {
    @Test(.timeLimit(.minutes(20)), arguments: ScreenTests.ids)
    func switchingLanguageGivesThePageOfTheOtherOne(_ course: String) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "idioma-\(course)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let result = await #expect(processExitsWith: .exitCode(ScreenTests.finished)) { [course = course as String, log = log as String] in
            freopen(log, "w", stderr)
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated { LanguageWalk.run(course) }
                exit(ScreenTests.finished)
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
            try await Task.sleep(for: .seconds(1100))
        }
        let lines = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n")
        if result == nil { Issue.record("\(course): o processo parou em \(lines.suffix(4).joined(separator: "\n"))") }
        let wrong = lines.filter { $0.hasPrefix("FICOU") || $0.hasPrefix("LINHAS") }
        #expect(wrong.isEmpty, "\(wrong.joined(separator: "\n"))")
        print(lines.last { $0.hasPrefix("FIM") } ?? "sem fim")
    }
}

@MainActor private enum LanguageWalk {
    @Observable final class Shown {
        var language = AppLanguage.pt
    }

    private struct Root: View {
        let content: AnyView
        let shown: Shown

        var body: some View {
            content
                .environment(\.textScale, 1)
                .environment(\.appLanguage, shown.language)
                .environment(\.locale, shown.language.locale)
                .environment(\.accessibilityEnabled, true)
        }
    }

    @MainActor private final class Screen {
        let host: any CourseHost
        let shown = Shown()
        let window: NSWindow

        init(_ entry: CourseEntry, _ language: AppLanguage) {
            var launch = LaunchOptions(defaults: UserDefaults())
            launch.test = "nenhum"
            host = entry.open(language, nil, launch, .none(entry.id))
            shown.language = language
            let root = (host as? SQLHost).map { AnyView(SQLUI.ContentView().environment($0.navigator).environment($0.app)) } ?? host.makeRoot()
            window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1300, height: 900), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: Root(content: root, shown: shown))
            window.orderBack(nil)
        }

        func settle(_ turns: Int = 12) {
            for _ in 0..<turns {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            }
        }

        private var page: NSScrollView? {
            ChapterWalk.scrolls(window.contentView!).filter { !markers($0).isEmpty }.first
        }

        private func markers(_ view: NSView) -> [RowMarker.Marker] {
            ((view as? RowMarker.Marker).map { [$0] } ?? []) + view.subviews.flatMap(markers)
        }

        var rows: [String] { page.map { markers($0).map(\.row).sorted() } ?? [] }

        var words: [String] { page.map { texts($0) } ?? [] }

        private func texts(_ node: Any) -> [String] {
            let node = node as AnyObject
            let own = ["accessibilityLabel", "accessibilityValue", "accessibilityTitle"].map { ChapterWalk.text(node, $0) }.filter { !$0.isEmpty && !$0.hasPrefix("<NS") }
            return own + (node.accessibilityChildren?() ?? []).flatMap(texts)
        }
    }

    static func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        Watchdog.shared.pet()
    }

    static func run(_ id: String) {
        let app = NSApplication.shared
        _ = app.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let entry = ScreenTests.courses.first { $0.id.rawValue == id }!
        let only = ProcessInfo.processInfo.environment["ROUTE"]?.split(separator: ",").map(String.init)
        let changing = Screen(entry, .pt), fresh = Screen(entry, .en)
        var looked = 0
        let start = ContinuousClock.now
        for place in entry.places(.pt) where only?.contains(place.route) ?? (place.route.hasPrefix("chapter:") || place.route.hasPrefix("reading:")) {
            say("· \(place.route)")
            changing.host.setLanguage(.pt)
            changing.shown.language = .pt
            changing.settle(4)
            changing.host.open(route: place.route, anchor: nil)
            fresh.host.open(route: place.route, anchor: nil)
            changing.settle()
            let before = changing.rows
            changing.host.setLanguage(.en)
            changing.shown.language = .en
            changing.settle()
            fresh.settle()
            looked += 1
            // O SQL só monta as linhas à vista, e um texto mais curto deixa ver mais uma: lá quem confere é o `guidesHaveTheSameShape`.
            if id != "sql", before != fresh.rows { say("LINHAS \(place.route): \(Set(before).symmetricDifference(fresh.rows).sorted().prefix(8))") }
            let expected = Set(fresh.words)
            if expected.isEmpty { say("LINHAS \(place.route): a página não abriu") }
            let left = changing.words.filter { !expected.contains($0) }
            if !left.isEmpty { say("FICOU \(place.route): \(left.prefix(6).map { "«\($0.prefix(90))»".replacing("\n", with: " ") })") }
        }
        say("FIM \(id): \(looked) leituras em \(ContinuousClock.now - start)")
    }
}
