import AppKit
import Foundation
import LearnCore
import SwiftUI
import Testing

/// What happens when the learner types into a figure, in every course: nothing, a space, a text
/// that is too long, symbols it doesn't know, an emoji. What didn't fit doesn't vanish silently:
/// either the field states the cap, or the figure says it didn't read it. And no text pushes the
/// figure out of the narrowest column.
///
/// The GLR one read the first seven tokens, left the rest in the field and said "aceita". Each
/// figure's verdict against another calculation is in the tests of each course (`TypedInputTests`,
/// in Parsers). `TYPED=<pasta>` writes what each field showed and one picture per text.
@MainActor @Suite(.serialized) struct TypedFigureTests {
    private static let typed = ["", " ", String(repeating: "a", count: 300), String(repeating: "1+", count: 150), String(repeating: "9", count: 60), "a👩‍👩‍👧é<b>&", "123", "((((", "]"]

    /// What a figure says about a text that stayed whole in the field, but not in the drawing, or
    /// that it rejected entirely.
    private static let excuse = /(?i)up to \d|até \d|too long|comprid|longer|does not fit|não cabe|more characters|mais \d+|\d+ more|not drawn|not shown|hidden|escondid|takes up|aceita até|only a |só (?:de )?a |not a number|não é um número|not an http|não é um endereço http|\d+ (?:bytes|characters|caracteres)/

    @Test(arguments: ["tcp", "database", "editor", "browser", "projection", "rust", "go", "shell", "sql", "parsers"].filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    })
    func noFigureCutsInSilence(course: String) throws {
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment, only = env["ONLY"]?.split(separator: ",").map(String.init)
        let figures = try Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { ($0, try SpokenFigureTests.views(course, $0)) })
        var seen: [String] = [], faults: [String] = []
        SpokenFigureTests.insideRunLoop {
            for language in AppLanguage.allCases {
                for (id, view) in figures[language]! where only?.contains(id) ?? true {
                    // A new figure per field: what was typed into the first one doesn't spoil the
                    // reading of the second.
                    @MainActor func fresh() -> NSView {
                        let host = SpokenFigureTests.show(view, language, width: 388)
                        Self.settle(host)
                        return host
                    }
                    for index in Self.fields(fresh()).indices {
                        let host = fresh()
                        for (turn, text) in Self.typed.enumerated() { autoreleasepool {
                            guard let field = Self.fields(host).dropFirst(index).first else { return }
                            Self.type(text, in: field)
                            Self.settle(host)
                            let shown = Self.fields(host).dropFirst(index).first?.stringValue ?? "", screen = SpokenFigureTests.read(host).flatMap(\.texts)
                            let says = screen.contains { $0 != shown && $0.contains(Self.excuse) }
                            seen.append("\(id)\t\(language.rawValue)\t\(index)\t\(text.prefix(24))\t\(shown.count)\t\(shown.prefix(40))\t\(screen.filter { $0 != shown && $0.contains(Self.excuse) }.prefix(3))")
                            if let folder = env["TYPED"], language == .en { SpokenFigureTests.photograph(host, "\(folder)/\(id)-\(index)-\(turn).png") }
                            if SpokenFigureTests.spill > 1 { faults.append("\(id) (\(language.rawValue)), campo \(index), \(text.prefix(12))…: a figura passa \(SpokenFigureTests.spill) pt da coluna") }
                            if shown != text, !says { faults.append("\(id) (\(language.rawValue)), campo \(index): \(text.prefix(12))… virou “\(shown.prefix(40))” e nada diz por quê") }
                            // A drawing that shows the whole text also works.
                            let draws = screen.contains { $0 != shown && $0.contains(text) } || screen.filter { $0.count == 1 && text.contains($0) }.count >= text.count
                            if shown == text, text.count > 100, !says, !draws { faults.append("\(id) (\(language.rawValue)), campo \(index): \(text.count) letras ficaram no campo e a figura não diz o que fez com elas") }
                        } }
                    }
                }
            }
        }
        SpokenFigureTests.window.contentView = nil
        if let folder = env["TYPED"] { try seen.joined(separator: "\n").write(toFile: folder + "/\(course).tsv", atomically: true, encoding: .utf8) }
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
    }

    private static func fields(_ view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { $0.isEditable && $0.isEnabled ? [$0] : [] } ?? []) + view.subviews.flatMap(fields)
    }

    /// Through the field editor, as the keyboard and pasting do, with Return at the end.
    private static func type(_ text: String, in field: NSTextField) {
        window.makeFirstResponder(field)
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.selectAll(nil)
        text.isEmpty ? editor.delete(nil) : editor.insertText(text, replacementRange: editor.selectedRange())
        settle(field)
        window.makeFirstResponder(nil)
    }

    private static var window: NSWindow { SpokenFigureTests.window }

    private static func settle(_ view: NSView) {
        for _ in 0..<3 {
            view.window?.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
        }
    }
}
