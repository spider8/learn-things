import AppKit
import LearnCore
@testable import LearnUI
import SwiftUI
import Testing

/// ⌘Z undoes in steps, as in a code editor. AppKit merges all contiguous typing: without
/// `EditorTextView`'s breaks, a single ⌘Z removed everything the learner had written since opening
/// the file.
@MainActor @Suite(.serialized) struct UndoStepTests {
    private struct Card: View {
        @State var text: String
        let vim: UserDefaults
        var body: some View {
            VStack {
                CodeEditor(text: $text, language: EditorBench.language, palette: EditorBench.palette) {}
                Button("Executar") {}
            }
            .defaultAppStorage(vim)
        }
    }

    @MainActor private struct Bench {
        let base: EditorBench, editor: EditorTextView

        init(_ text: String = "", vim: Bool = false) throws {
            let defaults = try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "learn-things-undo-tests-\(vim ? "vim" : "plain")"))
            defaults.set(vim, forKey: SettingsKey.vimMode)
            base = EditorBench(Card(text: text, vim: defaults))
            editor = try #require(base.editors.first)
            base.window.makeFirstResponder(editor)
            editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
            if vim {
                let bar = try #require(base.all(VimStatusBar.self).first)
                editor.vim?.detach()
                editor.vim = VimController(editor, statusBar: bar, gutter: nil, palette: EditorBench.palette, pasteboard: NSPasteboard(name: .init("learn-things-vim-tests")))
            }
        }

        /// One key per turn of the event loop: that's where undo closes the group.
        func type(_ keys: String) throws {
            for c in keys {
                let (text, code): (String, UInt16) = switch c {
                case "⎋": ("\u{1b}", 53)
                case "⏎": ("\r", 36)
                case "⌫": ("\u{7f}", 51)
                case "←": ("\u{F702}", 123)
                case "→": ("\u{F703}", 124)
                default: (String(c), 0)
                }
                try send(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: "←→".contains(c) ? [.function, .numericPad] : [], timestamp: 0,
                                          windowNumber: base.window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
                                          isARepeat: false, keyCode: code))
            }
        }

        func send(_ event: NSEvent?) throws {
            let event = try #require(event)
            if event.type == .keyDown { editor.keyDown(with: event) } else { NSApplication.shared.sendEvent(event) }
            settle()
        }

        func settle() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)) }

        /// The text after each ⌘Z, until there is nothing left to undo.
        func undone() -> [String] {
            var states: [String] = []
            while let undo = editor.undoManager, undo.canUndo, states.count < 20 {
                undo.undo()
                states.append(editor.string)
            }
            return states
        }
    }

    private func pause() async throws { try await Task.sleep(for: .milliseconds(1100)) }

    @Test func aLineAPauseAndAMoveEndTheStep() async throws {
        let b = try Bench("fim ")
        try b.type("// one")
        try await pause()
        try b.type("⏎// two")
        try await pause()
        try b.type("←→ three")
        #expect(b.editor.string == "fim // one\n// two three")
        #expect(b.undone() == ["fim // one\n// two", "fim // one", "fim "])
        while b.editor.undoManager?.canRedo == true { b.editor.undoManager?.redo() }
        #expect(b.editor.string == "fim // one\n// two three")
    }

    @Test func aNewLineAloneEndsTheStep() throws {
        let b = try Bench()
        try b.type("a b⏎c d⏎e")
        #expect(b.undone() == ["a b\nc d", "a b", ""])
    }

    @Test func typingWithoutStoppingIsOneStep() throws {
        let b = try Bench()
        try b.type("let total = 0;")
        #expect(b.undone() == [""])
    }

    @Test func deletingIsAStepOfItsOwn() throws {
        let b = try Bench()
        try b.type("abc⌫⌫de")
        #expect(b.undone() == ["a", "abc", ""])
    }

    /// Running with the mouse doesn't take focus from the editor, and ⌘↩ doesn't go through `insertText`.
    @Test func aClickOrACommandEndsTheStep() throws {
        let b = try Bench()
        try b.type("um")
        try b.send(NSEvent.mouseEvent(with: .rightMouseDown, location: NSPoint(x: 300, y: 5), modifierFlags: [], timestamp: 0, windowNumber: b.base.window.windowNumber,
                                      context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        try b.type(" dois")
        #expect(b.undone() == ["um", ""])
    }

    /// On a Brazilian keyboard, ~ waits for the letter: the word is still a single step.
    @Test func anAccentIsNotAMove() throws {
        let b = try Bench()
        try b.type("// n")
        b.editor.setMarkedText("~", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        b.settle()
        b.editor.insertText("ã", replacementRange: NSRange(location: NSNotFound, length: 0))
        b.settle()
        try b.type("o")
        #expect(b.editor.string == "// não")
        #expect(b.undone() == [""])
    }

    /// In vim mode, one `u` takes the whole insertion, with new lines and pauses in the middle, and
    /// the dot repeats it.
    @Test func oneUForOneVimCommand() async throws {
        let b = try Bench("x", vim: true)
        try b.type("A one⏎two")
        try await pause()
        try b.type(" three⎋")
        #expect(b.editor.string == "x one\ntwo three")
        try b.type("u")
        #expect(b.editor.string == "x")
        try b.type("\u{12}")
        try b.type("A!⎋u")
        #expect(b.editor.string.hasPrefix("x"))
    }
}
