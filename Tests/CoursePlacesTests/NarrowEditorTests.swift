import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLUI

/// Deeply indented code in a narrow column ended up with one letter per line. Here the real editor
/// changes width.
@MainActor @Test func aNarrowEditorKeepsRoomForTheContinuation() async throws {
    let code = "BEGIN\n" + String(repeating: " ", count: 24) + "v_restricao = CONSTRAINT_NAME, v_detalhe = PG_EXCEPTION_DETAIL;\nEND"
    let host = NSHostingView(rootView: CodeEditor(text: .constant(code), language: .sql, palette: CodePalette.editor, fontSize: 19.5))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 500), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    for width in [900, 380, 640, 380] as [CGFloat] {
        window.setContentSize(NSSize(width: width, height: 500))
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        let text = try #require(find(NSTextView.self, in: host))
        let layout = try #require(text.layoutManager), container = try #require(text.textContainer)
        layout.ensureLayout(for: container)
        let advance = (" " as NSString).size(withAttributes: [.font: try #require(text.font)]).width
        let columns = Int((container.size.width - 2 * container.lineFragmentPadding) / advance)
        var rows = 0
        layout.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: layout.numberOfGlyphs)) { _, _, _, _, _ in rows += 1 }
        let counted = code.split(separator: "\n").reduce(0) { $0 + CodeWrap.rows(of: $1, width: columns) }
        #expect(abs(rows - counted) <= 1, "\(width) pt, \(columns) letters: \(rows) lines on screen, \(counted) in the math")
        #expect(rows <= 9)
    }
}

@MainActor private func find<V: NSView>(_ type: V.Type, in view: NSView) -> V? {
    (view as? V) ?? view.subviews.lazy.compactMap { find(type, in: $0) }.first
}
