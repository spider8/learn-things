import AppKit
import Foundation
import LearnCore
import SwiftUI
import Testing

/// Each control taken to both extremes: the figure never writes a number that doesn't exist.
/// Whether its sentence is true at every point is checked by the math test, in the course.
/// `SWEPT=<pasta>` combines the controls two by two (about ten minutes) and writes the positions
/// and sentences of each stop, to read side by side. With `ONLY=<ids>`, also one picture per stop.
@MainActor @Suite(.serialized) struct SweptFigureTests {
    private static let broken = /\b[Nn]a[Nn]\b|\binf\b|(?:^|[^\w.,)\]])[-−]0(?:[.,]0+)?(?:$|[^\w.,])|Optional\(/
    private static let moved: Set<NSAccessibility.Role> = [.slider, .incrementor, .checkBox, .radioButton]

    @Test(arguments: ["tcp", "browser", "parsers", "projection"].filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    })
    func theExtremesStillSaySomething(course: String) throws {
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment, only = env["ONLY"]?.split(separator: ",").map(String.init), language = AppLanguage.en
        let figures = try SpokenFigureTests.views(course, language)
        var stops: [String] = [], faults: [String] = []
        SpokenFigureTests.insideRunLoop {
            for (id, view) in figures where only?.contains(id) ?? true {
                let host = SpokenFigureTests.show(view, language)
                var known = Set<String>()
                // Everything runs inside one run loop block: without a pool of its own, each read
                // of the tree stays in memory until the end.
                @MainActor func listen() -> [Said] {
                    autoreleasepool {
                        for _ in 0..<2 {
                            host.layoutSubtreeIfNeeded()
                            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
                        }
                        return SpokenFigureTests.read(host)
                    }
                }
                @MainActor func stop() {
                    let screen = listen()
                    let state = screen.filter { Self.moved.contains($0.role) && ($0.role != .radioButton || $0.value == "1") }.map { "\($0.label)=\($0.value)" }.joined(separator: "; ")
                    let notes = screen.filter { $0.role == .staticText }.map { $0.value.isEmpty ? $0.label : $0.value }
                    for text in notes where text.contains(Self.broken) && known.insert(text).inserted { faults.append("\(id): \(text)\n    com \(state)") }
                    let line = "\(id)\t\(state)\t\(notes.filter { $0.count > 28 }.map { $0.replacing("\n", with: "⏎") }.joined(separator: " ¶ "))"
                    guard known.insert(line).inserted else { return }
                    stops.append(line)
                    if let folder = env["SWEPT"], only != nil { SpokenFigureTests.photograph(host, "\(folder)/\(id)-\(stops.count).png") }
                }
                @MainActor func controls() -> [Said] { listen().filter { Self.moved.contains($0.role) && $0.enabled } }
                @MainActor func push(_ index: Int, up: Bool) {
                    guard let control = controls().dropFirst(index).first else { return }
                    guard control.role == .slider || control.role == .incrementor else {
                        _ = control.node.accessibilityPerformPress?()
                        return
                    }
                    var last = control.value
                    for _ in 0..<250 {
                        _ = up ? control.node.accessibilityPerformIncrement?() : control.node.accessibilityPerformDecrement?()
                        host.layoutSubtreeIfNeeded()
                        let now = controls().dropFirst(index).first?.value ?? last
                        if now == last { break }
                        last = now
                    }
                }
                stop()
                let all = controls()
                for first in all.indices {
                    for up in [false, true] where up || all[first].role == .slider || all[first].role == .incrementor {
                        push(first, up: up)
                        stop()
                        // The combination with the following controls; the earlier ones have
                        // already been through this one.
                        for second in all.indices where env["SWEPT"] != nil && second > first && all.count <= 9 {
                            for up in [false, true] where up || all[second].role == .slider { push(second, up: up); stop() }
                        }
                    }
                }
            }
        }
        SpokenFigureTests.window.contentView = nil
        if let folder = env["SWEPT"] { try stops.joined(separator: "\n").write(toFile: folder + "/\(course).tsv", atomically: true, encoding: .utf8) }
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
    }
}
