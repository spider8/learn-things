import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TestWindows
import Testing
@testable import ParsersUI
@testable import SQLUI

/// A text on top of another, or a control on top of a text, on any screen, with normal and large
/// type. `ScreenTests` only sees crashes; the stack that rose over the error message and the
/// controls over the caption passed.
///
/// The rectangles come from the accessibility tree, clipped by the scroll view each one is in: what
/// has scrolled out covers nothing. `COURSE=` and `ROUTE=` restrict, as there.
@Suite(.serialized) struct OverlapTests {
    @Test(.timeLimit(.minutes(30)), arguments: ScreenTests.ids)
    func nothingCoversATextOnAnyScreen(_ course: String) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "cobre-\(course)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let result = await #expect(processExitsWith: .exitCode(ScreenTests.finished)) { [course = course as String, log = log as String] in
            freopen(log, "w", stderr)
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated { OverlapWalk.run(course) }
                exit(ScreenTests.finished)
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
            try await Task.sleep(for: .seconds(1700))
        }
        let lines = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n")
        if result == nil { Issue.record("\(course): o processo parou em \(lines.suffix(4).joined(separator: "\n"))") }
        let covered = lines.filter { $0.hasPrefix("COBRE") }
        #expect(covered.isEmpty, "\(covered.joined(separator: "\n"))")
        print(lines.last { $0.hasPrefix("FIM") } ?? "sem fim")
    }
}

@MainActor private enum OverlapWalk {
    @Observable final class Letter { var scale: CGFloat = 1 }

    private struct Root: View {
        let content: AnyView
        let letter: Letter
        let language: AppLanguage
        let settings: UserDefaults

        var body: some View {
            content
                .defaultAppStorage(settings)
                .environment(\.textScale, letter.scale)
                .environment(\.appLanguage, language)
                .environment(\.locale, language.locale)
                .environment(\.accessibilityEnabled, true)
        }
    }

    private struct Piece {
        let name: String
        let frame: NSRect
        var text: String { name.trimmingCharacters(in: ["«", "»"]) }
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
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let suite = NSTemporaryDirectory() + "cobre-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        // Portuguese is the longer of the two; English has the same screen.
        let language = AppLanguage.pt
        let host = entry.open(language, nil, launch, .none(entry.id))
        let root = AnyView(CourseWindow(host.withoutServer))
        // The Bench on the technique that overflows the stack: that's where the stack and the error
        // message share the space.
        (host as? ParsersHost)?.app.bench.options.technique = .descent
        let letter = Letter()
        let window = OffscreenWindow(NSSize(width: 1060, height: 732))
        window.contentView = NSHostingView(rootView: Root(content: root, letter: letter, language: language, settings: settings))
        window.orderBack(nil)
        defer { window.close() }
        var seen = Set<String>(), looked = 0
        let start = ContinuousClock.now
        for place in entry.places(language) where only?.contains(place.route) ?? true {
            host.open(route: place.route, anchor: nil)
            for size in [NSSize(width: 1060, height: 732), NSSize(width: 1440, height: 900)] {
                window.setContentSize(size)
                for scale in [1, 1.5, 2] as [CGFloat] {
                    letter.scale = scale
                    let title = "\(place.route) a \(scale)× em \(Int(size.width))"
                    say("· \(title)")
                    for _ in 0..<6 {
                        window.contentView?.layoutSubtreeIfNeeded()
                        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
                    }
                    looked += 1
                    for (a, b) in overlaps(pieces(window.contentView!, in: window.convertToScreen(window.contentView!.frame))) {
                        let pair = "\(place.route) \(a.name) | \(b.name)"
                        if seen.insert(pair).inserted { say("COBRE \(title): \(a.name) \(a.frame.integral) | \(b.name) \(b.frame.integral)") }
                    }
                }
            }
        }
        say("FIM \(id): \(looked) telas olhadas em \(ContinuousClock.now - start)")
    }

    private static func pieces(_ node: Any, in clip: NSRect) -> [Piece] {
        let node = node as AnyObject
        let role = node.accessibilityRole?() as NSAccessibility.Role?
        let frame = node.accessibilityFrame?() as NSRect? ?? .zero
        if role == .scrollBar { return [] }
        if let role, [.staticText, .button, .radioButton, .checkBox, .slider, .popUpButton, .textField].contains(role) {
            let shown = frame.intersection(clip)
            guard shown.width > 1, shown.height > 1 else { return [] }
            let name = role == .staticText ? ChapterWalk.text(node, "accessibilityValue") : ChapterWalk.name(node)
            return [Piece(name: "«\(name.prefix(50))»".replacing("\n", with: " "), frame: shown)]
        }
        let inside = role == .scrollArea ? frame.intersection(clip) : clip
        return (node.accessibilityChildren?() ?? []).flatMap { pieces($0, in: inside) }
    }

    /// Two rectangles that overlap by more than a third of the smaller one's height. Less than that
    /// is line spacing.
    private static func overlaps(_ pieces: [Piece]) -> [(Piece, Piece)] {
        var found: [(Piece, Piece)] = []
        for (i, a) in pieces.enumerated() {
            for b in pieces[(i + 1)...] {
                let common = a.frame.intersection(b.frame)
                guard common.width > 6, common.height > min(a.frame.height, b.frame.height) / 3, a.name != b.name,
                      // A transparent button on top of what it names ("quadro 1" over the 1) covers nothing.
                      !a.name.contains(b.text), !b.name.contains(a.text) else { continue }
                found.append((a, b))
            }
        }
        return found
    }
}
