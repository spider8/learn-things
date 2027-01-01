import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TestWindows
import Testing
@testable import LearnThings

/// ⌘K with VoiceOver on: the panel opened and what was typed went into the editor underneath.
@Suite(.serialized) struct SearchFocusTests {
    /// Accessibility, once asked for, stays on for the whole process: each case gets its own.
    @Test(.timeLimit(.minutes(1))) func theFieldGetsTheKeyboard() async {
        await #expect(processExitsWith: .exitCode(SearchFocus.passed)) { await SearchFocus.check(accessibility: false) }
    }

    @Test(.timeLimit(.minutes(1))) func theFieldGetsTheKeyboardWithVoiceOver() async {
        await #expect(processExitsWith: .exitCode(SearchFocus.passed)) { await SearchFocus.check(accessibility: true) }
    }
}

@MainActor enum SearchFocus {
    /// Not 0: an event loop that stops also exits with 0.
    static let passed: Int32 = 33

    struct Root: View {
        let search: GlobalSearch
        @State private var code = "let a = 1"

        var body: some View {
            TextEditor(text: $code)
                .overlay(alignment: .top) {
                    if search.isPresented { SearchPanel(search: search, lang: .en, window: CGSize(width: 1000, height: 700)) { _ in } }
                }
        }
    }

    static func check(accessibility: Bool) async {
        let app = NSApplication.shared
        if accessibility { _ = app.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface") }
        let suite = NSTemporaryDirectory() + "busca-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        let search = GlobalSearch(defaults: settings)
        let window = OffscreenWindow(NSSize(width: 1000, height: 700))
        let host = NSHostingView(rootView: Root(search: search))
        window.contentView = host
        window.orderBack(nil)
        func turn() async {
            for _ in 0..<30 {
                host.layoutSubtreeIfNeeded()
                if accessibility { _ = host.accessibilityChildren() }
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
        await turn()
        window.makeFirstResponder(editor(in: host))
        await turn()
        search.toggle()
        await turn()
        let field = window.firstResponder as? NSTextView
        FileHandle.standardError.write(Data("first responder: \(String(describing: window.firstResponder))\n".utf8))
        settings.removePersistentDomain(forName: suite)
        exit(field?.isFieldEditor == true ? passed : 1)
    }

    static func editor(in view: NSView) -> NSTextView? {
        (view as? NSTextView) ?? view.subviews.lazy.compactMap { editor(in: $0) }.first
    }
}
