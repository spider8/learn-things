import AppKit
import Carbon.HIToolbox
import LearnCore

/// An editor's autocomplete: when the list opens, what the keys do with it and when it closes.
/// Focus never leaves the editor, which is what delivers the keys.
@MainActor final class CompletionController: NSObject {
    private unowned let textView: EditorTextView
    var complete: Completer?
    var language: AppLanguage = .en

    private(set) var list: CompletionList?
    private(set) var selected = 0
    private(set) lazy var panel = CompletionPanel { [weak self] in self?.accept($0) }
    /// How the list was requested, which holds until it closes.
    private var requested = false
    /// Where the cursor was at the last question: anywhere else the list no longer holds.
    private var caret = 0
    private var announced: String?
    private var monitor: Any?

    init(_ textView: EditorTextView) {
        self.textView = textView
    }

    var isOpen: Bool { list != nil }
    var selectedItem: CompletionItem? { list?.items[selected] }

    private var isAvailable: Bool {
        complete != nil && textView.isEditable && textView.vim?.isInserting != false && !textView.hasMarkedText()
    }

    // MARK: what happens in the editor

    /// False when the key goes on to the editor.
    func handle(_ e: NSEvent) -> Bool {
        let flags = e.modifierFlags.intersection([.command, .control, .option, .shift])
        guard isAvailable else { return false }
        if flags == .control, Int(e.keyCode) == kVK_Space {
            request()
            return true
        }
        guard isOpen, flags.isEmpty else { return false }
        switch Int(e.keyCode) {
        case kVK_UpArrow: move(-1)
        case kVK_DownArrow: move(1)
        case kVK_Tab, kVK_Return, kVK_ANSI_KeypadEnter: accept(selected)
        case kVK_Escape: close()
        default: return false
        }
        return true
    }

    /// The learner's request: ⌃Space, or the system's ⌥Esc and F5.
    func request() { ask(requested: true) }

    /// After each keystroke or deletion. Paste, undo and "Start over" don't go through here.
    func typed(dot: Bool) {
        if isOpen { ask(requested: requested) } else if dot { ask(requested: false) }
    }

    func caretMoved() {
        if isOpen, textView.selectedRange() != NSRange(location: caret, length: 0) { close() }
    }

    // MARK: the list

    private func ask(requested: Bool) {
        let selection = textView.selectedRange()
        guard isAvailable, selection.length == 0, textView.window?.firstResponder === textView,
              let new = complete?(textView.string, selection.location, requested), !new.items.isEmpty else { return close() }
        let opening = !isOpen
        self.requested = requested
        caret = selection.location
        list = new
        selected = 0
        if opening { watch() }
        guard let place = place() else { return close() }
        panel.show(new.items, at: place, pointSize: textView.font?.pointSize ?? 13, opening: opening, over: textView, language: language)
        announce()
    }

    private func move(_ delta: Int) {
        guard let list else { return }
        selected = (selected + delta + list.items.count) % list.items.count
        panel.select(selected)
        announce()
    }

    func accept(_ index: Int) {
        guard let list, list.items.indices.contains(index) else { return }
        let item = list.items[index]
        close()
        // Only what is missing goes in: that way ⌘Z brings back `s.ma` with the cursor at the end,
        // not with `ma` selected.
        let typed = (textView.string as NSString).substring(with: list.range)
        let kept = ((typed as NSString).commonPrefix(with: item.insertion, options: .literal) as NSString).length
        let range = NSRange(location: list.range.location + kept, length: list.range.length - kept)
        let rest = (item.insertion as NSString).substring(from: kept)
        // Without the two breaks, ⌘Z would take along what was typed before or after.
        textView.breakUndoCoalescing()
        guard textView.shouldChangeText(in: range, replacementString: rest) else { return }
        textView.replaceCharacters(in: range, with: rest)
        textView.didChangeText()
        textView.breakUndoCoalescing()
        textView.typing { textView.setSelectedRange(NSRange(location: list.range.location + item.caret, length: 0)) }
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    @objc func close() {
        guard isOpen else { return }
        list = nil
        announced = nil
        NotificationCenter.default.removeObserver(self)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        panel.dismiss()
    }

    // MARK: where it goes

    /// The cursor's line on screen, starting at the word the list completes.
    private func place() -> NSRect? {
        guard let list, textView.window != nil else { return nil }
        let line = textView.firstRect(forCharacterRange: NSRange(location: caret, length: 0), actualRange: nil)
        let word = textView.firstRect(forCharacterRange: NSRange(location: list.range.location, length: 0), actualRange: nil)
        // A word broken across two lines starts on the upper one.
        return abs(word.minY - line.minY) < 1 ? NSRect(x: word.minX, y: line.minY, width: 0, height: line.height) : line
    }

    /// The text scrolled, in the editor or in the page around it: the list goes along while the
    /// cursor is visible.
    @objc private func follow() {
        guard !textView.isTyping else { return }
        guard let place = place(), let window = textView.window else { return close() }
        let local = textView.convert(window.convertFromScreen(place), from: nil)
        let visible = textView.visibleRect
        if local.midY > visible.minY, local.midY < visible.maxY { panel.move(to: place) } else { close() }
    }

    private func watch() {
        let center = NotificationCenter.default
        for name in [NSWindow.didResignKeyNotification, NSWindow.willMoveNotification, NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            center.addObserver(self, selector: #selector(close), name: name, object: textView.window)
        }
        center.addObserver(self, selector: #selector(close), name: NSApplication.didResignActiveNotification, object: nil)
        var view = textView.superview
        while let v = view {
            if v is NSClipView {
                v.postsBoundsChangedNotifications = true
                center.addObserver(self, selector: #selector(follow), name: NSView.boundsDidChangeNotification, object: v)
            }
            view = v.superview
        }
        // A button may get the click or the ⌘↩ without the editor knowing or losing focus.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                if event.type == .keyDown ? event.modifierFlags.contains(.command) : event.window !== self.panel { self.close() }
            }
            return event
        }
    }

    /// VoiceOver focus stays in the editor, so the choice has to be spoken.
    private func announce() {
        guard let list, let item = selectedItem, item.name != announced, let window = textView.window else { return }
        announced = item.name
        let position = language.t("\(selected + 1) of \(list.items.count)", "\(selected + 1) de \(list.items.count)")
        NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [
            .announcement: "\(item.name), \(item.kind.title(language)), \(position)",
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}
