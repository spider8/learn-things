import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing

/// Quanto o app para a cada ⌘+ num capítulo aberto. `COURSE=rust ROUTE=chapter:ownership,chapter:x`.
@Suite(.serialized) struct LetterCostTests {
    @Observable final class Letter { var scale: CGFloat = 1 }
    struct Root: View {
        let content: AnyView
        let letter: Letter
        var body: some View { content.environment(\.textScale, letter.scale).environment(\.appLanguage, .pt) }
    }

    @MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["COST"] != nil)) func cost() async throws {
        _ = NSApplication.shared
        let entry = ScreenTests.courses.first { $0.id.rawValue == ScreenTests.ids[0] }!
        let only = ProcessInfo.processInfo.environment["ROUTE"]?.split(separator: ",").map(String.init)
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let host = entry.open(.pt, nil, launch, .none(entry.id))
        let letter = Letter()
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1060, height: 732), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Root(content: AnyView(CourseWindow(host.withoutServer)), letter: letter))
        window.orderBack(nil)
        for place in entry.places(.pt) where only?.contains(place.route) ?? place.route.hasPrefix("chapter:") {
            letter.scale = 1
            host.open(route: place.route, anchor: nil)
            try await Task.sleep(for: .seconds(1.5))
            var worst = Duration.zero, all: [String] = []
            for scale in Array(repeating: [1.1, 1.25, 1.5, 1.25, 1.1, 1] as [CGFloat], count: Int(ProcessInfo.processInfo.environment["COST"]!)!).joined() {
                let clock = ContinuousClock.now
                letter.scale = scale
                for _ in 0..<3 { window.contentView?.layoutSubtreeIfNeeded(); await Task.yield() }
                let took = ContinuousClock.now - clock
                worst = max(worst, took)
                all.append(took.formatted(.units(allowed: [.milliseconds], width: .narrow)))
                try await Task.sleep(for: .milliseconds(600))
            }
            print("CUSTO \(place.route) \(all.joined(separator: " "))")
        }
        window.contentView = nil
        window.close()
        withExtendedLifetime(host) {}
    }
}
