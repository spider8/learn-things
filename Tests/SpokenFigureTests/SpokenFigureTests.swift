import AppKit
import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import GoUI
import GoCore
import CodeUI
import CodeCore
@testable import ParsersCore
@testable import ParsersUI
@testable import ProjectionUI
@testable import RustUI
import RustCore
@testable import ShellUI
import ShellCore
@testable import SQLCore
@testable import SQLUI
@testable import TCPUI

/// What the screen reader finds in a figure, read from the window's own accessibility tree.
struct Said {
    let role: NSAccessibility.Role
    let label: String
    let value: String
    let help: String
    let enabled: Bool
    let node: AnyObject

    var texts: [String] { [label, value, help] }
}

/// Every figure of every course, in the screen reader's voice. `TURNS=60` also operates the
/// controls, and `SPOKEN=<pasta>` writes what was heard, one line per element.
@MainActor @Suite(.serialized) struct SpokenFigureTests {
    static let courses: [(id: String, figures: CourseFigures, code: (any CodeLanguage)?)] = [
        ("tcp", TCPFigures.all, nil), ("database", DatabaseFigures.all, nil), ("editor", EditorFigures.all, nil), ("browser", BrowserFigures.all, nil),
        ("projection", ProjectionFigures.all, nil), ("rust", RustFigures.all, RustLanguage()), ("go", GoFigures.all, GoLanguage()), ("shell", ShellFigures.all, ShellLanguage()),
        ("sql", SQLFigures.all, nil),
    ]

    /// A single window for all courses: opening and closing hundreds of them takes the process down.
    static let window = {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 1200), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }()

    /// How far the figure in the window goes past the width it got.
    static var spill: CGFloat = 0

    /// A figure in the test window, at the height it asks for, as in the chapter's scroll view.
    /// `WIDE=388`, `BIG=1.5` and `LIGHT=1` change the width, the type size and the theme of the
    /// pictures.
    static func show(_ view: some View, _ language: AppLanguage, width: Double = 780) -> NSView {
        let env = ProcessInfo.processInfo.environment
        func number(_ name: String, _ usual: Double) -> Double { env[name].flatMap(Double.init) ?? usual }
        let wide = number("WIDE", width)
        let host = NSHostingView(rootView: view
            .environment(\.appLanguage, language).environment(\.accessibilityEnabled, true).environment(\.textScale, number("BIG", 1))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { spill = $0 - wide }
            .frame(width: wide).fixedSize(horizontal: false, vertical: true)
            .background(Color(nsColor: .textBackgroundColor)))
        window.appearance = NSAppearance(named: env["LIGHT"] == nil ? .darkAqua : .aqua)
        window.contentView = host
        return host
    }

    /// Waits for the animation to finish: in the middle of it the picture shows two texts, one on
    /// top of the other.
    static func photograph(_ view: NSView, _ path: String) {
        for _ in 0..<12 {
            view.layoutSubtreeIfNeeded()
            view.window?.setContentSize(view.fittingSize)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        guard let photo = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: photo)
        try? photo.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
    }

    static func views(_ course: String, _ language: AppLanguage) throws -> [(String, AnyView)] {
        if course == "parsers" {
            let defaults = try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "spoken-\(UUID().uuidString)"))
            let model = try ParsersUI.CourseModel(language: language, launch: LaunchOptions(defaults: defaults), study: .none(.parsers))
            return try ParsersCore.Guide.load(from: ParsersCore.ResourceLocator.directory(for: language)).chapters.flatMap(\.blocks).compactMap {
                if case .demo(let demo) = $0 { (demo.id, AnyView(DemoView(demo: demo).environment(model))) } else { nil }
            }
        }
        let c = courses.first { $0.id == course }!
        return c.figures.ids.map { ($0, AnyView(c.figures.draw($0)!.environment(\.courseFigures, c.figures).environment(\.codeLanguage, c.code))) }
    }

    @Test(arguments: ["tcp", "database", "editor", "browser", "projection", "rust", "go", "shell", "sql", "parsers"].filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    })
    func figuresSpeakPlainly(course: String) throws {
        // SwiftUI only builds the tree when someone asks for it.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment
        let turns = env["TURNS"].flatMap(Int.init) ?? 0, only = env["ONLY"]?.split(separator: ",").map(String.init)
        var heard: [String] = [], faults: [String] = []
        let figures = try Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { ($0, try Self.views(course, $0)) })
        Self.insideRunLoop {
            for language in AppLanguage.allCases {
                for (id, view) in figures[language]! where only?.contains(id) ?? true {
                    let host = NSHostingView(rootView: view.environment(\.appLanguage, language).environment(\.accessibilityEnabled, true).frame(width: 780))
                    Self.window.contentView = host
                    var known = Set<String>()
                    Self.walk(host, language, turns: turns) { screen in
                        for said in screen {
                            let line = ([course, id, language.rawValue, said.role.rawValue] + said.texts).map { $0.replacing("\n", with: "⏎").replacing("\t", with: " ") }.joined(separator: "\t")
                            if known.insert(line).inserted { heard.append(line) }
                        }
                        for fault in Self.faults(screen, marksPlace: Self.marksPlace.contains(id), new: { known.insert($0).inserted }) where known.insert(fault).inserted { faults.append("\(id) (\(language.rawValue)): \(fault)") }
                    }
                }
            }
        }
        #expect(!heard.isEmpty)
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
        if let folder = env["SPOKEN"] { try heard.joined(separator: "\n").write(toFile: folder + "/\(course).tsv", atomically: true, encoding: .utf8) }
    }

    /// A button pressed through accessibility tells the running event loop to stop. If it is the
    /// process's loop, the tests end right there, with code 0 and without a word: here what stops
    /// is an inner loop.
    static func insideRunLoop(_ body: @escaping () -> Void) {
        var done = false
        CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
            body()
            done = true
            // The notice that this loop's deadline passed was consumed by the inner ones: without
            // another, it slept forever.
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
        while !done { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
        // A button's stop request sometimes arrives late: let it still find a loop from here.
        for _ in 0..<20 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
    }

    // MARK: What is wrong

    private static let controls: Set<NSAccessibility.Role> = [.button, .radioButton, .radioGroup, .checkBox, .slider, .incrementor, .popUpButton, .menuButton, .textField, .textArea]

    private static let plurals = /(?:^|[^\w.,\/:+*×−-])1 (bytes|bits|words|palavras|lines|linhas|items|itens|rows|pages|páginas|letters|letras|times|vezes|steps|passos|characters|caracteres|spaces|espaços|calls|chamadas|nodes|nós|cells|células|trees|árvores|tokens|states|estados|runes|runas|values|valores|elements|elementos|files|arquivos|pieces|pedaços|segments|segmentos|quadros|points|pontos)\b/

    /// Figures whose current state, node or line is a text with the selected trait on purpose. In the
    /// others it can only come from a ✓: those symbols bring the trait along.
    private static let marksPlace: Set<String> = [
        "chomsky-ladder", "demo-lr", "job-control", "lr-conflict-lab", "maximal-munch-runner", "mode-stack", "shm-hash-probe",
        "subset-construction", "subset-growth", "test-arguments",
    ]

    private static func faults(_ screen: [Said], marksPlace: Bool, new isNew: (String) -> Bool) -> [String] {
        let visible = Set(screen.filter { $0.role == .staticText }.map(\.value).filter { $0.count > 30 })
        return screen.flatMap { said -> [String] in
            var faults: [String] = []
            let control = controls.contains(said.role)
            if !marksPlace, [.staticText, .image].contains(said.role), said.node.isAccessibilitySelected?() == true { faults.append("a check mark says it is selected: \(said.label) \(said.value)") }
            if control, said.label.isEmpty { faults.append("no name: \(said.role.rawValue) \(said.value)") }
            if !control, visible.contains(said.label) { faults.append("says the note twice: \(said.label)") }
            for text in said.texts where !text.isEmpty && isNew(text) {
                // A text's value is what is on screen, and there a backtick is code from Shell, Go
                // or an error.
                if text != said.value || said.role != .staticText, text.contains(/\*\*[^\s*][^*]*\*\*|`[^`]+`/), !text.hasPrefix("error") { faults.append("markup: \(text)") }
                if text.contains(plurals) { faults.append("plural of 1: \(text)") }
            }
            return faults
        }
    }

    // MARK: The walk

    /// Advances the steps to the end. With `turns`, then presses the least used control and starts over.
    private static func walk(_ host: NSView, _ language: AppLanguage, turns: Int, _ hear: ([Said]) -> Void) {
        func listen() -> [Said] {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
            host.layoutSubtreeIfNeeded()
            let screen = read(host)
            hear(screen)
            return screen
        }
        let next = language.t("Next step", "Próximo passo")
        let player = [language.t("Play", "Reproduzir"), language.t("Pause", "Pausar"), language.t("Previous step", "Passo anterior"), language.t("Step", "Passo")]
        // The steps are the same in both languages: without `TURNS`, only Portuguese goes through them.
        let limit = turns > 0 || language == .pt ? 40 : 0
        var used: [Int: Int] = [:], left = turns, steps = 0
        _ = listen()
        var screen = listen()
        while true {
            if steps < limit, let step = screen.first(where: { $0.label == next && $0.enabled }) {
                steps += 1
                _ = step.node.accessibilityPerformPress?()
                screen = listen()
                continue
            }
            let choices = screen.enumerated().filter { [.button, .radioButton, .checkBox, .slider, .incrementor].contains($0.element.role) && $0.element.enabled && !player.contains($0.element.label) }
            guard left > 0, let pick = choices.min(by: { used[$0.offset, default: 0] < used[$1.offset, default: 0] }) else { return }
            left -= 1
            steps = 0
            used[pick.offset, default: 0] += 1
            if pick.element.role == .slider || pick.element.role == .incrementor {
                for _ in 0..<12 {
                    _ = used[pick.offset]! % 2 == 1 ? pick.element.node.accessibilityPerformDecrement?() : pick.element.node.accessibilityPerformIncrement?()
                    screen = listen()
                }
            } else {
                _ = pick.element.node.accessibilityPerformPress?()
                screen = listen()
            }
        }
    }

    static func read(_ node: Any) -> [Said] {
        let node = node as AnyObject
        // A styled `Text` returns NSAttributedString where the protocol promises String.
        func text(_ name: String) -> String {
            guard node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue() else { return "" }
            return (found as? NSAttributedString)?.string ?? "\(found)"
        }
        let label = text("accessibilityLabel")
        let said = Said(
            role: (node.accessibilityRole?() as NSAccessibility.Role?) ?? .unknown, label: label.isEmpty ? text("accessibilityTitle") : label,
            value: text("accessibilityValue"), help: text("accessibilityHelp"), enabled: node.isAccessibilityEnabled?() ?? true, node: node
        )
        // The arrows of a stepper and those of a scroll bar belong to the system, with no name of their own.
        return [said] + ([.incrementor, .scrollBar].contains(said.role) ? [] : node.accessibilityChildren?() ?? []).flatMap(read)
    }
}
