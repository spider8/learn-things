import AppKit
import LearnCore
@testable import LearnUI
import SwiftUI
import Testing

/// Editors in a window that never appears.
@MainActor final class EditorBench {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 500), styleMask: [.titled], backing: .buffered, defer: true)

    init(_ content: some View) {
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.contentView?.layoutSubtreeIfNeeded()
    }

    var editors: [EditorTextView] { all(EditorTextView.self) }

    func all<V: NSView>(_ type: V.Type) -> [V] {
        func walk(_ view: NSView) -> [V] { (view as? V).map { [$0] } ?? view.subviews.flatMap(walk) }
        return window.contentView.map(walk) ?? []
    }

    static let palette = EditorPalette(text: .labelColor, accent: .systemBlue, lineNumber: .secondaryLabelColor, error: .systemRed, warning: .systemOrange) { _ in .labelColor }
    static let language = EditorLanguage(editing: EditingStyle(indent: "  ", lineComment: "//", openers: ["{", "("], splitsPairs: true, indentsByLevel: true)) { _ in [] }
}

@MainActor @Suite struct CodeEditorTests {
    private struct TwoCards: View {
        @State var a = ""
        @State var b = ""
        var body: some View {
            VStack {
                CodeEditor(text: $a, language: EditorBench.language, palette: EditorBench.palette)
                CodeEditor(text: $b, language: EditorBench.language, palette: EditorBench.palette)
            }
        }
    }

    /// With vim, the gutter counts from the cursor; the error beside it says "linha 7", and so does its line.
    @Test func markedLinesKeepTheirRealNumber() throws {
        let bench = EditorBench(TwoCards())
        let gutter = LineNumberGutter(textView: try #require(bench.editors.first), palette: EditorBench.palette)
        gutter.marks = [7: .error]
        #expect((5...8).map { gutter.number(of: $0, caretLine: 5) } == [5, 1, 7, 3])
        gutter.focusLine = 8
        #expect(gutter.number(of: 8, caretLine: 5) == 8)
        #expect(gutter.number(of: 6, caretLine: nil) == 6)
    }

    /// The Rust Playground's tabs: switching files doesn't mix up or lose each one's undo.
    @Test(arguments: [false, true]) func eachFileKeepsItsUndo(vim: Bool) throws {
        let bench = EditorBench(TwoCards())
        let editor = try #require(bench.editors.first), coordinator = try #require(editor.delegate as? CodeEditor.Coordinator)
        func type(_ text: String) {
            editor.insertText(text, replacementRange: NSRange(location: (editor.string as NSString).length, length: 0))
            editor.breakUndoCoalescing()
        }
        coordinator.setVim(vim)
        coordinator.load("a", as: "a.rs")
        type("1")
        coordinator.load("b", as: "b.rs")
        #expect(editor.undoManager?.canUndo == false)
        type("2")
        coordinator.load("a1", as: "a.rs")
        editor.undoManager?.undo()
        #expect(editor.string == "a")
        editor.undoManager?.redo()
        #expect(editor.string == "a1")
        coordinator.replace(with: "novo")
        editor.undoManager?.undo()
        #expect(editor.string == "a1")
        // b.rs changed from outside while it wasn't showing.
        coordinator.load("outro", as: "b.rs")
        #expect(editor.undoManager?.canUndo == false && editor.string == "outro")
    }

    /// With the window's undo, asking the first one removed what was typed in the second.
    @Test func undoStaysInItsOwnEditor() throws {
        let bench = EditorBench(TwoCards())
        try #require(bench.editors.count == 2)
        let (a, b) = (bench.editors[0], bench.editors[1])
        for (editor, text) in [(a, "primeiro"), (b, "segundo")] {
            bench.window.makeFirstResponder(editor)
            editor.insertText(text, replacementRange: editor.selectedRange())
            editor.breakUndoCoalescing()
        }
        a.undoManager?.undo()
        #expect(a.string == "" && b.string == "segundo")
    }
}

@MainActor @Suite struct VimControllerTests {
    private struct Cards: View {
        @State var texts: [String]
        let sharesPage: Bool
        var body: some View {
            VStack {
                ForEach(texts.indices, id: \.self) { i in
                    CodeEditor(text: $texts[i], language: EditorBench.language, palette: EditorBench.palette, sharesPage: sharesPage)
                }
            }
        }
    }

    @MainActor private struct Bench {
        let base: EditorBench, bars: [VimStatusBar]
        var editors: [EditorTextView] { base.editors }

        /// Presses keys in the editor: `⎋` is Esc, `⏎` is Enter and `®` is ⌃r.
        func type(_ keys: String, in i: Int = 0) throws {
            let editor = editors[i]
            base.window.makeFirstResponder(editor)
            for c in keys {
                let (text, code): (String, UInt16) = switch c { case "⎋": ("\u{1b}", 53); case "⏎": ("\r", 36); case "®": ("\u{12}", 15); default: (String(c), 0) }
                let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: c == "®" ? .control : [], timestamp: 0, windowNumber: base.window.windowNumber,
                                                          context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
                if editor.vim?.handle(event) != true { c == "⏎" ? editor.insertNewline(nil) : editor.insertText(text, replacementRange: editor.selectedRange()) }
            }
        }
    }

    /// Vim mode turned on by hand, with a separate pasteboard: neither the settings nor what's
    /// copied on the Mac change with the tests.
    private func bench(_ texts: [String], sharesPage: Bool = false) throws -> Bench {
        let base = EditorBench(Cards(texts: texts, sharesPage: sharesPage))
        let bars = base.all(VimStatusBar.self)
        try #require(base.editors.count == texts.count && bars.count == texts.count)
        for (editor, bar) in zip(base.editors, bars) {
            editor.vim = VimController(editor, statusBar: bar, gutter: nil, palette: EditorBench.palette, pasteboard: NSPasteboard(name: .init("learn-things-vim-tests")))
        }
        return Bench(base: base, bars: bars)
    }

    private func labels(_ bar: VimStatusBar) -> [String] {
        bar.subviews.flatMap(\.subviews).compactMap { ($0 as? NSTextField)?.stringValue }.filter { !$0.isEmpty }
    }

    @Test func commandsEditTheTextAndUndo() throws {
        let b = try bench(["let total = soma(1, 2);"])
        try b.type("wciwvalor⎋")
        #expect(b.editors[0].string == "let valor = soma(1, 2);")
        try b.type("f(ci(x⎋")
        #expect(b.editors[0].string == "let valor = soma(x);")
        try b.type("uu")
        #expect(b.editors[0].string == "let total = soma(1, 2);")
    }

    /// Enter and `o` use the editor's indent.
    @Test func openingALineKeepsTheEditorIndent() throws {
        let b = try bench(["fn a() {\n}"])
        try b.type("ox⏎y⎋")
        #expect(b.editors[0].string == "fn a() {\n  x\n  y\n}")
        try b.type("u")
        #expect(b.editors[0].string == "fn a() {\n}")
    }

    /// Undoing back to a known text, in the window's undo, would spend the other card's steps.
    @Test func undoLeavesTheOtherCardAlone() throws {
        let b = try bench(["um dois", "tres quatro"])
        try b.type("dw", in: 0)
        try b.type("dw", in: 1)
        try b.type("uuu", in: 0)
        #expect(b.editors[0].string == "um dois" && b.editors[1].string == "quatro")
    }

    /// ⌘Z selects what it brought back. Removing that selection called the selection notification
    /// again, endlessly, and crashed the app.
    @Test func commandZInNormalModeLeavesNoSelection() throws {
        let b = try bench(["um dois tres"])
        try b.type("wdw")
        #expect(b.editors[0].string == "um tres")
        b.editors[0].undoManager?.undo()
        #expect(b.editors[0].string == "um dois tres")
        #expect(b.editors[0].selectedRange().length == 0)
        b.editors[0].undoManager?.redo()
        #expect(b.editors[0].string == "um tres")
        #expect(b.editors[0].selectedRange().length == 0)
    }

    @Test func controlRRedoesWhatCommandZUndid() throws {
        let b = try bench(["um dois tres"])
        try b.type("wdw")
        b.editors[0].undoManager?.undo()
        #expect(b.editors[0].string == "um dois tres")
        try b.type("®")
        #expect(b.editors[0].string == "um tres")
        try b.type("u")
        #expect(b.editors[0].string == "um dois tres")
        try b.type("®")
        #expect(b.editors[0].string == "um tres")
    }

    /// `.` repeated everything there was between the two ends of what was typed.
    @Test func movingTheCaretWhileTypingStartsAnotherInsertion() throws {
        let b = try bench(["um\ndois\ntres"])
        try b.type("Ax")
        b.editors[0].moveDown(nil)
        try b.type("y⎋")
        #expect(b.editors[0].string == "umx\ndoiys\ntres")
        try b.type("j0.")
        #expect(b.editors[0].string == "umx\ndoiys\nytres")
        try b.type("uu")
        #expect(b.editors[0].string == "umx\ndois\ntres")
    }

    @Test func enterBetweenBracesIsStillTyping() throws {
        let b = try bench([""])
        try b.type("i{}")
        b.editors[0].moveLeft(nil)
        try b.type("⏎x⎋")
        #expect(b.editors[0].string == "{\n  x\n}")
        try b.type("u")
        #expect(b.editors[0].string == "{}")
    }

    @Test func commentingWhileTypingIsNotRepeated() throws {
        let b = try bench(["um\ndois"])
        try b.type("Ax")
        b.editors[0].toggleComment(nil)
        b.editors[0].moveRight(nil)
        try b.type("⎋")
        let before = b.editors[0].string
        try b.type("G$.")
        #expect(b.editors[0].string == before + "x")
    }

    /// "Restore" in the middle of typing: the status band stayed in Insert and `u` lost what had been typed.
    @Test func newTextFromOutsideEndsTheInsertion() throws {
        let b = try bench(["um"])
        try b.type("A dois")
        (b.editors[0].delegate as? CodeEditor.Coordinator)?.replace(with: "original")
        #expect(b.editors[0].vim?.isInserting == false)
        try b.type("u")
        #expect(b.editors[0].string == "um dois")
        try b.type("u")
        #expect(b.editors[0].string == "um")
    }

    @Test func onlyTheFocusedCardShowsTheBar() throws {
        let b = try bench(["um", "dois"], sharesPage: true)
        try b.type("d", in: 1)
        b.editors.forEach { $0.vim?.refresh() }
        #expect(labels(b.bars[0]).isEmpty)
        #expect(labels(b.bars[1]) == ["Normal", "d"])
        #expect(b.bars.allSatisfy { !$0.isHidden })
    }

    @Test func turningItOffGivesTheEditorBack() throws {
        let b = try bench(["um"])
        b.editors[0].vim?.detach()
        b.editors[0].vim = nil
        #expect(b.bars[0].isHidden && b.editors[0].insertionPointColor == EditorBench.palette.accent)
        try b.type("x")
        #expect(b.editors[0].string == "xum")
    }
}
