import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TestWindows
import Testing

/// What VoiceOver finds on the screens around the figures, which `SpokenFigureTests` doesn't see:
/// the sidebar, the chapter, the exercise and the panel, in the real window. `SPOKEN=<folder>`
/// writes what was heard, one line per element; `COURSE=` and `ROUTE=` narrow it down.
@Suite struct SpokenScreenTests {
    @Test(.timeLimit(.minutes(10)), arguments: ScreenTests.ids)
    func screensSpeakPlainly(_ course: String) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "spoken-\(course)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let result = await #expect(processExitsWith: .exitCode(ScreenTests.finished)) { [course = course as String, log = log as String] in
            freopen(log, "w", stderr)
            await SpokenWalk.run(course)
            exit(ScreenTests.finished)
        }
        let lines = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n")
        if result == nil { Issue.record("\(course): the process stopped at \(lines.suffix(4).joined(separator: "\n"))") }
        let faults = lines.filter { $0.hasPrefix("FAULT") }
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
        print(lines.last { $0.hasPrefix("END") } ?? "no end")
    }
}

@MainActor private enum SpokenWalk {
    struct Said {
        let role: String, label: String, value: String, selected: Bool
        var line: String { [role, label, value, selected ? "selected" : ""].map { $0.replacing("\n", with: "⏎") }.joined(separator: "\t") }
    }

    static func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        Watchdog.shared.pet()
    }

    static func run(_ id: String) async {
        // SwiftUI only builds the tree when someone asks for it.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment
        let only = env["ROUTE"]?.split(separator: ",").map(String.init)
        let entry = ScreenTests.courses.first { $0.id.rawValue == id }!
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let suite = NSTemporaryDirectory() + "spoken-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        var heard: [String] = [], known = Set<String>(), opened = 0
        for language in AppLanguage.allCases {
            let host = entry.open(language, nil, launch, .none(entry.id))
            let window = OffscreenWindow(NSSize(width: 1240, height: 860))
            window.contentView = NSHostingView(rootView: CourseWindow(host.withoutServer).defaultAppStorage(settings)
                .environment(\.appLanguage, language).environment(\.locale, language.locale).environment(\.accessibilityEnabled, true))
            window.setContentSize(NSSize(width: 1240, height: 860))
            window.orderBack(nil)
            // Chapters and exercises number in the hundreds and share the same frame.
            var kinds: [Substring: Int] = [:]
            for place in entry.places(language) where only?.contains(place.route) ?? true {
                let kind = place.route.prefix { $0 != ":" }
                kinds[kind, default: 0] += 1
                if only == nil, kinds[kind]! > 3 { continue }
                say("· \(language.rawValue) \(place.route)")
                host.open(route: place.route, anchor: nil)
                for _ in 0..<12 {
                    window.contentView?.layoutSubtreeIfNeeded()
                    try? await Task.sleep(for: .milliseconds(10))
                }
                opened += 1
                let screen = read(window.contentView!)
                if env["SPOKEN"] != nil { heard += screen.map { "\(language.rawValue)\t\(place.route)\t\($0.line)" } }
                for fault in faults(screen, place) where known.insert("\(kind) \(fault)").inserted { say("FAULT \(language.rawValue) \(place.route): \(fault)") }
            }
            window.close()
            withExtendedLifetime(host) {}
        }
        if let folder = env["SPOKEN"] { try? heard.joined(separator: "\n").write(toFile: folder + "/\(id).tsv", atomically: true, encoding: .utf8) }
        say("END \(id): \(opened) screens")
    }

    static func faults(_ screen: [Said], _ place: CoursePlace) -> [String] {
        let headings = Set(screen.filter { $0.role == "AXHeading" }.flatMap { [$0.label, $0.value] })
        let titles = Set([place.title] + place.sections.map(\.title))
        return screen.flatMap { said -> [String] in
            var faults: [String] = []
            if said.role == "AXStaticText", titles.contains(said.value), !headings.contains(said.value) { faults.append("title without the heading trait: \(said.value)") }
            if said.role == "AXStaticText", said.value.wholeMatch(of: /[▸▶▾✓✗•→←↑↓↕]/) != nil { faults.append("reads an ornament: \(said.value)") }
            // Full Path and the automaton of this chapter do mark the current step.
            if said.selected, !["path", "chapter:lexico"].contains(place.route), ["AXStaticText", "AXImage"].contains(said.role) { faults.append("a check mark says it is selected: \(said.label) \(said.value)") }
            if said.label.isEmpty, said.value.wholeMatch(of: /\d+%/) != nil { faults.append("a percentage of nothing: \(said.role) \(said.value)") }
            return faults
        }
    }

    static func read(_ node: Any) -> [Said] {
        let node = node as AnyObject
        let role = (node.accessibilityRole?() as NSAccessibility.Role?)?.rawValue ?? "?"
        let label = ChapterWalk.text(node, "accessibilityLabel")
        let value = ChapterWalk.text(node, "accessibilityValue")
        let said = Said(role: role, label: label.isEmpty ? ChapterWalk.text(node, "accessibilityTitle") : label,
                        value: value.isEmpty ? ChapterWalk.text(node, "accessibilityValueDescription") : value, selected: node.isAccessibilitySelected?() ?? false)
        return [said] + (["AXIncrementor", "AXScrollBar"].contains(role) ? [] : node.accessibilityChildren?() ?? []).flatMap(read)
    }
}
