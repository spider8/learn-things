import AppKit
import LearnCore
import SwiftUI
import Testing
@testable import SQLCore
@testable import SQLUI

/// Chapter 17 the way a tester was using it when the app stopped answering twice: the window at 1440×900, the examples
/// running against the server while the page scrolls, the figures' options pressed and the page going up between them.
/// `ChapterWalkTests` goes through every control, but without the server. `STALL=<seconds>` turns this one on, and
/// `CHAPTER=c14` picks another chapter. A turn of the main loop that takes 8 s leaves a `sample` in the temporary folder.
@Suite(.serialized) struct ChapterStallTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["STALL"] != nil), .timeLimit(.minutes(30)))
    func theChapterAnswersWhileItsExamplesRun() async throws {
        // In its own process: the screens spin inner loops, which would end the test process in silence.
        let result = await #expect(processExitsWith: .success, observing: [\.standardErrorContent]) {
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated { exit(ChapterStall().run() ? EXIT_SUCCESS : EXIT_FAILURE) }
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
            try await Task.sleep(for: .seconds(1700))
        }
        print(String(decoding: result?.standardErrorContent ?? [], as: UTF8.self).split(separator: "\n").filter { $0.hasPrefix("STALL") }.joined(separator: "\n"))
    }
}

@MainActor private final class ChapterStall {
    private let environment = ProcessInfo.processInfo.environment
    private let guardian = Guardian()
    private var worst: [(Duration, String)] = []
    private var turns = 0, results = 0

    func run() -> Bool {
        let chapter = environment["CHAPTER"] ?? "c17"
        let end = ContinuousClock.now + .seconds(Int(environment["STALL"] ?? "") ?? 60)
        guardian.start()
        var round = 0
        while ContinuousClock.now < end {
            round += 1
            autoreleasepool { visit(chapter, round: round) }
        }
        try? DatabaseTests.shared.server.stop()
        for (took, what) in worst.prefix(5) { say("STALL \(took) \(what)") }
        say("STALL \(chapter): \(round) visits, \(turns) turns, \(results) of them with an example's result in view")
        return results > 0 && worst.first.map { $0.0 < .seconds(2) } ?? false
    }

    private func visit(_ chapter: String, round: Int) {
        let width = round.isMultiple(of: 3) ? CGFloat.random(in: 1060...1500).rounded() : 1440
        let place = "visit \(round), \(Int(width)) pt"
        let screen = try! LiveScreen(.overview, size: NSSize(width: width, height: 900), bar: true, motion: true, language: round.isMultiple(of: 2) ? .pt : .en)
        defer { timed("\(place): closing", 20) { screen.close() } }
        timed("\(place): opening", .random(in: 20...900)) { screen.navigator.go(.chapter(chapter)) }
        func page() -> NSScrollView? { screen.window.contentView.flatMap(Self.tallest) }
        func scroll(to y: CGFloat) {
            guard let page = page() else { return }
            let end = max(0, (page.documentView?.frame.height ?? 0) - page.contentView.bounds.height), y = min(max(0, y), end)
            timed("\(place): scrolling to \(Int(y)) of \(Int(end))", .random(in: 5...120)) {
                page.contentView.scroll(to: NSPoint(x: 0, y: y))
                page.reflectScrolledClipView(page.contentView)
            }
        }
        for _ in 0..<6 { scroll(to: .greatestFiniteMagnitude) }
        for _ in 0..<150 {
            guard let page = page(), page.contentView.bounds.minY > 0 else { break }
            scroll(to: page.contentView.bounds.minY - 650)
            guard Bool.random() else { continue }
            if screen.words.contains(where: { $0.uppercased().hasPrefix("RESULT") }) { results += 1 }
            for option in Self.options(page).filter({ Self.inView($0, page) }).shuffled().prefix(4) {
                timed("\(place): pressing \(Self.label(option)) at \(Int(page.contentView.bounds.minY))", .random(in: 5...150)) { _ = option.accessibilityPerformPress?() }
            }
        }
    }

    /// How long the main thread went without coming back, beyond the pause asked for.
    private func timed(_ what: String, _ pause: Int, _ act: () -> Void) {
        guardian.watch(what)
        let took = ContinuousClock().measure {
            act()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: Double(pause) / 1000))
        } - .milliseconds(pause)
        turns += 1
        worst = Array((worst + [(took, what)]).sorted { $0.0 > $1.0 }.prefix(5))
    }

    private func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }

    private static func tallest(_ view: NSView) -> NSScrollView? {
        func all(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all) }
        return all(view).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }
    }

    /// A figure's options and steps. The other buttons leave the page or open a menu.
    private static func options(_ node: Any) -> [AnyObject] {
        let node = node as AnyObject
        let role = node.accessibilityRole?() as NSAccessibility.Role?
        if let role, [.radioButton, .checkBox, .button].contains(role) {
            let steps = ["Next step", "Próximo passo", "Previous step", "Passo anterior", "Play", "Reproduzir"]
            return node.isAccessibilityEnabled?() == true && (role != .button || steps.contains(label(node))) ? [node] : []
        }
        return (node.accessibilityChildren?() ?? []).flatMap(options)
    }

    private static func inView(_ node: AnyObject, _ page: NSScrollView) -> Bool {
        guard let frame = node.accessibilityFrame?() as NSRect?, let window = page.window else { return false }
        return window.convertToScreen(page.convert(page.bounds, to: nil)).insetBy(dx: 0, dy: 60).contains(NSPoint(x: frame.midX, y: frame.midY))
    }

    private static func label(_ node: AnyObject) -> String { (node.accessibilityLabel?() as String?) ?? "" }
}

/// Samples the process from another thread when a turn doesn't end, before the time limit takes the evidence away.
private final class Guardian: @unchecked Sendable {
    private let lock = NSLock()
    private var since = ContinuousClock.now, what = "", told = false

    func watch(_ text: String) { lock.withLock { since = .now; what = text; told = false } }

    func start() {
        Thread.detachNewThread { [self] in
            while true {
                Thread.sleep(forTimeInterval: 0.5)
                let stuck = lock.withLock { () -> String? in
                    guard !told, ContinuousClock.now - since > .seconds(8) else { return nil }
                    told = true
                    return what
                }
                guard let stuck else { continue }
                let file = FileManager.default.temporaryDirectory.appending(path: "stall-\(UUID().uuidString).txt").path
                FileHandle.standardError.write(Data("STALL stuck in \(stuck); sample in \(file)\n".utf8))
                let sample = Process()
                sample.executableURL = URL(filePath: "/usr/bin/sample")
                sample.arguments = ["\(getpid())", "3", "-file", file]
                try? sample.run()
                sample.waitUntilExit()
            }
        }
    }
}
