import AppKit
import LearnCore
@testable import LearnUI
import SwiftUI
import Testing

/// Editores numa janela que nunca aparece.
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

    /// Com o vim, a margem conta a partir do cursor; o erro ao lado diz "linha 7", e a linha dele também.
    @Test func markedLinesKeepTheirRealNumber() throws {
        let bench = EditorBench(TwoCards())
        let gutter = LineNumberGutter(textView: try #require(bench.editors.first), palette: EditorBench.palette)
        gutter.marks = [7: .error]
        #expect((5...8).map { gutter.number(of: $0, caretLine: 5) } == [5, 1, 7, 3])
        gutter.focusLine = 8
        #expect(gutter.number(of: 8, caretLine: 5) == 8)
        #expect(gutter.number(of: 6, caretLine: nil) == 6)
    }

    /// As abas do Rascunho do Rust: trocar de arquivo não mistura nem perde o desfazer de cada um.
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
        // O b.rs mudou por fora enquanto não estava à mostra.
        coordinator.load("outro", as: "b.rs")
        #expect(editor.undoManager?.canUndo == false && editor.string == "outro")
    }

    /// Com o desfazer da janela, pedir ao primeiro tirava o que foi digitado no segundo.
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

        /// Aperta teclas no editor: `⎋` é o Esc, `⏎`, o Enter e `®`, o ⌃r.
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

    /// O modo vim ligado à mão, com uma área de transferência à parte: nem os ajustes nem o que
    /// está copiado no Mac mudam com os testes.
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

    /// O Enter e o `o` usam o recuo do editor.
    @Test func openingALineKeepsTheEditorIndent() throws {
        let b = try bench(["fn a() {\n}"])
        try b.type("ox⏎y⎋")
        #expect(b.editors[0].string == "fn a() {\n  x\n  y\n}")
        try b.type("u")
        #expect(b.editors[0].string == "fn a() {\n}")
    }

    /// Desfazer até um texto conhecido, no desfazer da janela, gastaria os passos do outro cartão.
    @Test func undoLeavesTheOtherCardAlone() throws {
        let b = try bench(["um dois", "tres quatro"])
        try b.type("dw", in: 0)
        try b.type("dw", in: 1)
        try b.type("uuu", in: 0)
        #expect(b.editors[0].string == "um dois" && b.editors[1].string == "quatro")
    }

    /// O ⌘Z seleciona o que trouxe de volta. Tirar essa seleção chamava o aviso de seleção de novo,
    /// sem fim, e fechava o app.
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

    /// O `.` repetia tudo o que havia entre as duas pontas do que foi digitado.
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

    /// "Restaurar" no meio da digitação: a faixa ficava em Inserir e o `u` perdia o que foi digitado.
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
