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
    static let language = EditorLanguage(editing: EditingStyle(indent: "  ", lineComment: "//", openers: ["{", "("], splitsPairs: true)) { _ in [] }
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
