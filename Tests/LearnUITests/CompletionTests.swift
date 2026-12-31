import AppKit
import LearnCore
@testable import LearnUI
import SwiftUI
import Testing

@MainActor @Suite struct CompletionTests {
    @MainActor @Observable final class Model {
        var text: String
        var document = 0
        var editable = true
        init(_ text: String) { self.text = text }
    }

    private struct Card: View {
        @Bindable var model: Model
        let complete: Completer?
        let defaults: UserDefaults
        var onRun: (() -> Void)?
        var body: some View {
            CodeEditor(text: $model.text, language: EditorLanguage(editing: EditorBench.language.editing, complete: complete) { _ in [] },
                       palette: EditorBench.palette, document: model.document, editable: model.editable, onRun: onRun)
                .defaultAppStorage(defaults)
        }
    }

    private nonisolated static let items = [
        CompletionItem(name: "match", kind: .method, signature: "match(p: Pattern): string | null", doc: "Consome `p` se ele casa.", insertion: "match()", caret: 6),
        CompletionItem(name: "mark", kind: .method, signature: "mark(): number", insertion: "mark()"),
        CompletionItem(name: "eof", kind: .method, signature: "eof(): boolean", insertion: "eof()"),
        CompletionItem(name: "pos", kind: .property, signature: "pos: number"),
    ]

    /// After the dot, filters by the start of the word. On request, without a dot too.
    private static let completer: Completer = { text, caret, requested in
        let before = (text as NSString).substring(to: caret)
        let word = String(before.reversed().prefix { $0.isLetter }.reversed())
        guard requested || before.dropLast(word.count).hasSuffix(".") else { return nil }
        let found = items.filter { $0.name.hasPrefix(word.lowercased()) }
        let length = (word as NSString).length
        return found.isEmpty ? nil : CompletionList(range: NSRange(location: caret - length, length: length), items: found)
    }

    @MainActor private struct Bench {
        let base: EditorBench, model: Model, editor: EditorTextView
        var completion: CompletionController { editor.completion }
        var names: [String] { completion.list?.items.map(\.name) ?? [] }

        /// A real key, through the AppKit path: shortcuts first, then `keyDown`.
        func press(_ characters: String, _ code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = []) throws {
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: base.window.windowNumber,
                                                      context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
            if !editor.performKeyEquivalent(with: event), !flags.contains(.command) { editor.keyDown(with: event) }
            // Each key is an event: undo closes the step on the run loop turn.
            settle()
        }

        func settle() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)) }

        func type(_ keys: String) throws {
            for c in keys {
                switch c {
                case "⎋": try press("\u{1b}", 53)
                case "⏎": try press("\r", 36)
                case "⇥": try press("\t", 48)
                case "⌫": try press("\u{7f}", 51)
                case "↑": try press("\u{F700}", 126, [.function, .numericPad])
                case "↓": try press("\u{F701}", 125, [.function, .numericPad])
                case "←": try press("\u{F702}", 123, [.function, .numericPad])
                case "␣": try press("\0", 49, .control)
                default: try press(String(c))
                }
            }
        }
    }

    private func bench(_ text: String = "", complete: Completer? = completer, editable: Bool = true, vim: Bool = false, onRun: (() -> Void)? = nil) throws -> Bench {
        let model = Model(text)
        model.editable = editable
        // Separate settings: the editor checks vim mode on every update, and the Mac's don't change.
        let defaults = try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "learn-things-completion-tests-\(vim ? "vim" : "plain")"))
        defaults.set(vim, forKey: SettingsKey.vimMode)
        let base = EditorBench(Card(model: model, complete: complete, defaults: defaults, onRun: onRun))
        let editor = try #require(base.editors.first)
        base.window.makeFirstResponder(editor)
        editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        try #require((editor.vim != nil) == vim)
        if vim {
            let bar = try #require(base.all(VimStatusBar.self).first)
            editor.vim?.detach()
            editor.vim = VimController(editor, statusBar: bar, gutter: nil, palette: EditorBench.palette, pasteboard: NSPasteboard(name: .init("learn-things-vim-tests")))
        }
        return Bench(base: base, model: model, editor: editor)
    }

    // MARK: opening and filtering

    @Test func theDotOpensAndTypingFilters() throws {
        let b = try bench()
        try b.type("s")
        #expect(!b.completion.isOpen)
        try b.type(".")
        #expect(b.names == ["match", "mark", "eof", "pos"])
        try b.type("ma")
        #expect(b.names == ["match", "mark"])
        try b.type("t")
        #expect(b.names == ["match"])
        try b.type("⌫⌫")
        #expect(b.names == ["match", "mark"])
        try b.type("x")
        #expect(!b.completion.isOpen && b.editor.string == "s.mx")
        try b.type("⌫")
        #expect(!b.completion.isOpen)
    }

    @Test func controlSpaceOpensWithoutTheDotAndAfterEsc() throws {
        let b = try bench("ma")
        try b.type("␣")
        #expect(b.names == ["match", "mark"])
        // The request holds while the list is open.
        try b.type("t")
        #expect(b.names == ["match"])
        try b.type("⎋")
        #expect(!b.completion.isOpen)
        try b.type("␣")
        #expect(b.names == ["match"])
        #expect(b.editor.string == "mat")
    }

    /// ⌃Space may belong to the system, which uses it to switch keyboards: ⌥Esc and F5 do the same.
    @Test(arguments: [("\u{1b}", UInt16(53), NSEvent.ModifierFlags.option), ("\u{F708}", 96, .function)])
    func theSystemShortcutOpens(_ characters: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags) throws {
        let b = try bench("ma")
        try b.press(characters, code, flags)
        #expect(b.names == ["match", "mark"])
        try b.type("⎋⎋")
        #expect(!b.completion.isOpen && b.editor.string == "ma")

        let vim = try bench("ma", vim: true)
        try vim.press(characters, code, flags)
        #expect(!vim.completion.isOpen && vim.editor.vim?.isInserting == false)
        try vim.type("A")
        for _ in 1...2 {
            try vim.press(characters, code, flags)
            #expect(vim.names == ["match", "mark"] && vim.editor.vim?.isInserting == true)
        }

        let plain = try bench("ma", complete: nil)
        try plain.press(characters, code, flags)
        #expect(!plain.completion.isOpen && plain.editor.string == "ma")
    }

    @Test func nothingOpensWithoutACompleterOrInAReadOnlyEditor() throws {
        let plain = try bench(complete: nil)
        try plain.type("s.")
        #expect(!plain.completion.isOpen && plain.editor.string == "s.")
        try plain.type("␣")
        #expect(!plain.completion.isOpen)
        let still = try bench("s.", editable: false)
        try still.type("␣.")
        #expect(!still.completion.isOpen && still.editor.string == "s.")
    }

    // MARK: choosing

    @Test func arrowsWrapAround() throws {
        let b = try bench()
        try b.type("s.↑")
        #expect(b.completion.selectedItem?.name == "pos")
        try b.type("↓")
        #expect(b.completion.selectedItem?.name == "match")
        try b.type("↓↓")
        #expect(b.completion.selectedItem?.name == "eof")
        #expect(b.completion.panel.content.table.selectedRow == 2)
        #expect(b.editor.selectedRange() == NSRange(location: 2, length: 0))
    }

    /// The scroll bar stays hidden: half a row in view says the list goes on.
    @Test func aLongListShowsThatItGoesOn() {
        func rows(_ count: Int) -> CGFloat {
            let view = CompletionView { _ in }
            view.show((0..<count).map { CompletionItem(name: "a\($0)", kind: .property, signature: "a\($0)") },
                      pointSize: 13, keepingWidth: false, language: .en)
            view.frame.size = view.fittingSize(maxHeight: 600)
            view.layoutSubtreeIfNeeded()
            return view.table.visibleRect.height / view.table.rowHeight
        }
        #expect(rows(3) == 3)
        #expect(rows(8) == 8)
        #expect(rows(9) == 8.5)
    }

    /// The row was read with the signature, the icon's symbol name and the signature again.
    @Test func aSuggestionIsReadOnce() throws {
        let view = CompletionView { _ in }
        view.show([CompletionItem(name: "eof", kind: .method, signature: "eof(): boolean")], pointSize: 13, keepingWidth: false, language: .pt)
        let row = try #require(view.table.rowView(atRow: 0, makeIfNecessary: true))
        #expect(row.accessibilityLabel() == "eof(): boolean, método")
        #expect(row.accessibilityChildren()?.isEmpty == true)
        let cell = try #require(view.table.view(atColumn: 0, row: 0, makeIfNecessary: true))
        let parts = [cell] + cell.subviews
        #expect(parts.count == 3 && parts.allSatisfy { !$0.isAccessibilityElement() })
        #expect(cell.subviews.compactMap { ($0 as? NSControl)?.cell }.allSatisfy { !$0.isAccessibilityElement() })
    }

    @Test(arguments: ["⇥", "⏎"]) func tabAndReturnAccept(_ key: String) throws {
        let b = try bench()
        try b.type("s.ma" + key)
        #expect(b.editor.string == "s.match()" && b.model.text == "s.match()")
        #expect(b.editor.selectedRange() == NSRange(location: 8, length: 0))
        #expect(!b.completion.isOpen)
        try b.type("x")
        #expect(b.editor.string == "s.match(x)")
    }

    /// The letter case comes from the suggestion, not from what was typed.
    @Test func acceptingReplacesTheWholeWord() throws {
        let b = try bench()
        try b.type("s.MA↓⇥")
        #expect(b.editor.string == "s.mark()" && b.editor.selectedRange().location == 8)
        b.editor.undoManager?.undo()
        #expect(b.editor.string == "s.MA")
    }

    @Test func acceptingIsOneUndoStep() throws {
        let b = try bench()
        try b.type("s.ma⇥")
        b.editor.undoManager?.undo()
        #expect(b.editor.string == "s.ma" && b.model.text == "s.ma")
        #expect(b.editor.selectedRange() == NSRange(location: 4, length: 0))
        #expect(!b.completion.isOpen)
        b.editor.undoManager?.redo()
        #expect(b.editor.string == "s.match()" && !b.completion.isOpen)
    }

    @Test func clickingARowAcceptsIt() throws {
        let b = try bench()
        try b.type("s.")
        let table = b.completion.panel.content.table
        let row = table.rect(ofRow: 2)
        let point = table.convert(NSPoint(x: row.midX, y: row.midY), to: nil)
        let click = try #require(NSEvent.mouseEvent(with: .leftMouseDown, location: point, modifierFlags: [], timestamp: 0,
                                                    windowNumber: b.completion.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        table.mouseDown(with: click)
        #expect(b.editor.string == "s.eof()" && b.base.window.firstResponder === b.editor)
        #expect(!b.completion.panel.canBecomeKey)
    }

    // MARK: closing

    @Test func escClosesWithoutReachingAnyoneElse() throws {
        let b = try bench()
        try b.type("s.")
        let esc = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: b.base.window.windowNumber,
                                                context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
        // This is where a sheet's Cancel button would catch Esc.
        #expect(b.editor.performKeyEquivalent(with: esc))
        #expect(!b.completion.isOpen && b.editor.string == "s.")
    }

    @Test func movingTheCaretOrLosingFocusCloses() throws {
        let b = try bench()
        try b.type("s.ma←")
        #expect(!b.completion.isOpen && b.editor.selectedRange().location == 3)
        try b.type("␣")
        #expect(b.completion.isOpen)
        b.editor.setSelectedRange(NSRange(location: 0, length: 0))
        #expect(!b.completion.isOpen)
        b.editor.setSelectedRange(NSRange(location: 4, length: 0))
        try b.type("␣")
        #expect(b.completion.isOpen)
        b.base.window.makeFirstResponder(nil)
        #expect(!b.completion.isOpen)
    }

    @Test(arguments: [NSWindow.didResignKeyNotification, NSWindow.didMoveNotification, NSWindow.didResizeNotification])
    func theWindowChangingCloses(_ name: Notification.Name) throws {
        let b = try bench()
        try b.type("s.")
        #expect(b.completion.isOpen)
        NotificationCenter.default.post(name: name, object: b.base.window)
        #expect(!b.completion.isOpen)
    }

    @Test func scrollingTakesTheListAlongUntilTheCaretHides() throws {
        let b = try bench(String(repeating: "linha\n", count: 100))
        b.editor.scrollRangeToVisible(b.editor.selectedRange())
        try b.type("s.")
        let clip = try #require(b.editor.enclosingScrollView?.contentView)
        let before = b.completion.panel.frame, top = clip.bounds.minY
        try #require(b.completion.isOpen && top > 200)
        clip.scroll(to: NSPoint(x: 0, y: top - 6))
        #expect(b.completion.isOpen && b.completion.panel.frame != before)
        clip.scroll(to: .zero)
        #expect(!b.completion.isOpen)
    }

    @Test func leavingTheWindowCloses() throws {
        let b = try bench()
        try b.type("s.")
        b.base.window.contentView = nil
        #expect(!b.completion.isOpen)
    }

    @Test func pasteAndUndoNeverOpenAndClose() throws {
        let b = try bench()
        let board = NSPasteboard(name: .init("learn-things-completion-tests"))
        board.clearContents()
        board.setString("s.", forType: .string)
        #expect(b.editor.readSelection(from: board, type: .string))
        #expect(b.editor.string == "s." && !b.completion.isOpen)
        try b.type("m")
        #expect(!b.completion.isOpen)
        try b.type("⌫␣")
        #expect(b.completion.isOpen)
        #expect(b.editor.readSelection(from: board, type: .string))
        #expect(!b.completion.isOpen)
        try b.type("␣")
        #expect(b.completion.isOpen)
        b.editor.undoManager?.undo()
        #expect(!b.completion.isOpen)
        b.editor.undoManager?.redo()
        #expect(!b.completion.isOpen)
    }

    @Test func newTextOrAnotherFileCloses() throws {
        let b = try bench()
        try b.type("s.")
        b.model.text = "outro."
        b.settle()
        b.base.window.contentView?.layoutSubtreeIfNeeded()
        #expect(b.editor.string == "outro." && !b.completion.isOpen)
        b.editor.setSelectedRange(NSRange(location: 6, length: 0))
        try b.type("␣")
        #expect(b.completion.isOpen)
        b.model.document = 1
        b.model.text = "arquivo."
        b.settle()
        b.base.window.contentView?.layoutSubtreeIfNeeded()
        #expect(b.editor.string == "arquivo." && !b.completion.isOpen)
    }

    @Test func commandReturnRunsAndCloses() throws {
        var runs = 0
        let b = try bench(onRun: { runs += 1 })
        try b.type("s.")
        try b.press("\r", 36, .command)
        #expect(runs == 1 && !b.completion.isOpen && b.editor.string == "s.")
    }

    /// An accent waiting for its letter belongs to the input method, with all its keys.
    @Test func markedTextKeepsItsKeys() throws {
        let b = try bench()
        try b.type("s.")
        b.editor.setMarkedText("´", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(!b.completion.isOpen && b.editor.hasMarkedText())
        b.editor.insertText("é", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(b.editor.string == "s.é" && !b.completion.isOpen)
    }

    // MARK: vim mode

    @Test func inVimTheFirstEscClosesAndTheSecondLeavesInsert() throws {
        let b = try bench(vim: true)
        try b.type("x.")
        #expect(!b.completion.isOpen)
        try b.type("is.ma")
        let start = b.editor.string
        #expect(b.names == ["match", "mark"])
        try b.type("⎋")
        #expect(!b.completion.isOpen && b.editor.vim?.isInserting == true)
        try b.type("⎋")
        #expect(b.editor.vim?.isInserting == false && b.editor.string == start)
        try b.type("␣")
        #expect(!b.completion.isOpen)
    }

    /// Leaving Insert with ⌃C also closes it.
    @Test func leavingInsertAnyWayCloses() throws {
        let b = try bench(vim: true)
        try b.type("is.")
        #expect(b.completion.isOpen)
        try b.press("\u{3}", 8, .control)
        #expect(!b.completion.isOpen && b.editor.vim?.isInserting == false)
    }

    @Test func vimRepeatsAndUndoesWhatWasAccepted() throws {
        let b = try bench(vim: true)
        try b.type("is.↓⇥;⎋")
        #expect(b.editor.string == "s.mark();")
        try b.type("u")
        #expect(b.editor.string == "")
        try b.type("is.eo⇥⎋.")
        #expect(b.editor.string == "s.eof(s.eof())" && !b.completion.isOpen)
    }

    // MARK: the little window

    @Test func thePanelStaysOnScreenAndAlignsTheNames() {
        let screen = NSRect(x: 0, y: 0, width: 1000, height: 800), size = NSSize(width: 400, height: 200)
        let line = NSRect(x: 300, y: 500, width: 0, height: 16)
        let below = CompletionPanel.frame(size, line: line, nameOffset: 30, above: false, in: screen)
        #expect(below.minX == 270 && below.maxY < line.minY)
        #expect(CompletionPanel.frame(size, line: line, nameOffset: 30, above: true, in: screen).minY > line.maxY)
        for corner in [NSRect(x: 990, y: 5, width: 0, height: 16), NSRect(x: 2, y: 790, width: 0, height: 16)] {
            for above in [true, false] { #expect(screen.contains(CompletionPanel.frame(size, line: corner, nameOffset: 30, above: above, in: screen))) }
        }
    }

    @Test func theWidthHoldsAndTheDocFollowsTheSelection() throws {
        let b = try bench()
        try b.type("s.")
        let frame = b.completion.panel.frame
        #expect((320...560).contains(frame.width) && b.completion.panel.content.doc.stringValue == "Consome p se ele casa.", "without the backticks")
        try b.type("↓")
        #expect(b.completion.panel.frame.width == frame.width && b.completion.panel.frame.minX == frame.minX)
        #expect(b.completion.panel.content.doc.isHidden && b.completion.panel.frame.height < frame.height)
        try b.type("p")
        #expect(b.names == ["pos"] && b.completion.panel.frame.width == frame.width && b.completion.panel.frame.minX == frame.minX)
        #expect(!b.completion.panel.isVisible)
    }
}
