import AppKit

/// The text selected on screen is the drawn one, with the `LineGlue` glue, and in Terminal a
/// `$(ls)` with it is a syntax error. SwiftUI doesn't let you swap what it copies. But ⌘C, Edit ›
/// Copy and right-click are all menu commands, and the menu notifies after each one: that is when
/// the glue comes out.
@MainActor public final class CleanCopy: NSObject {
    private let pasteboard: NSPasteboard

    public init(_ pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(menuSent), name: NSMenu.didSendActionNotification, object: nil)
    }

    @objc private func menuSent(_ note: Notification) {
        guard (note.userInfo?["MenuItem"] as? NSMenuItem)?.action == #selector(NSText.copy(_:)) else { return }
        // In a text field, what is copied is what the learner wrote.
        if !(NSApplication.shared.keyWindow?.firstResponder is NSTextView) { LineGlue.loosen(pasteboard) }
    }
}
