import AppKit
import LearnCore

/// NSTextView with the code editing you expect, in the language's style: Tab inserts one level
/// (four spaces in Rust, a tab in Go, two spaces in shell, TypeScript and SQL), Enter keeps the
/// indentation and goes one level deeper after a block opener (`{`, `(`, `then`, `do`), and a
/// closer (`}`, `)`, `fi`, `done`) goes back one level when typed at the start of the line.
final class EditorTextView: NSTextView {
    var style = EditingStyle(indent: "    ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true)
    var onRun: (() -> Void)?
    var onAppearanceChange: (() -> Void)?
    var onWidthChange: (() -> Void)?
    /// Vim mode, when it is on.
    var vim: VimController?
    private(set) lazy var completion = CompletionController(self)
    /// In the middle of typing or deleting. Any other change to the text closes the list.
    private(set) var isTyping = false

    /// Typing and deleting are separate undo steps.
    private enum Keystroke { case typing, deleting }
    private var lastKeystroke: (kind: Keystroke, at: ContinuousClock.Instant)?
    private var clicks: Any?
    private var isComposing = false

    private static let pairs: [String: String] = ["(": ")", "{": "}", "[": "]"]
    private var indent: String { style.indent }
    /// How many spaces count as one level, for someone who pasted code indented with spaces.
    private var spacesPerLevel: Int { indent == "\t" ? 4 : indent.count }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onAppearanceChange?()
    }

    override func insertTab(_ sender: Any?) {
        if selectedRange().length > 0 { shiftLines(by: 1) } else { insertText(indent, replacementRange: selectedRange()) }
    }

    override func insertBacktab(_ sender: Any?) { shiftLines(by: -1) }

    override func insertNewline(_ sender: Any?) {
        closeUndoStep()
        dedentIfClosing()
        let ns = string as NSString
        let caret = selectedRange().location
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: caret - lineRange.location))
        var leading = String(before.prefix { $0 == " " || $0 == "\t" })
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        if opensBlock(trimmed) {
            leading += indent
            // Between `{` and the `}` right after it, Enter opens an empty line in the middle.
            if style.splitsPairs, let open = trimmed.last {
                let after = caret < ns.length ? ns.substring(with: NSRange(location: caret, length: 1)) : ""
                if after == Self.pairs[String(open)] {
                    let closing = String(leading.dropLast(indent.count))
                    insertText("\n" + leading + "\n" + closing, replacementRange: selectedRange())
                    typing { setSelectedRange(NSRange(location: caret + 1 + (leading as NSString).length, length: 0)) }
                    return
                }
            }
        }
        insertText("\n" + leading, replacementRange: selectedRange())
    }

    /// The line ends with a block opener: a `{` attached to what comes before, or a whole word such
    /// as `then` (and not the end of `undo`).
    private func opensBlock(_ trimmed: String) -> Bool {
        let lastWord = trimmed.split(whereSeparator: { $0 == " " || $0 == ";" }).last.map(String.init) ?? ""
        return style.openers.contains { opener in
            Self.pairs[opener] != nil ? trimmed.hasSuffix(opener) : lastWord == opener
        }
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        if let s = insertString as? String {
            if style.openers.contains(where: { Self.pairs[$0] == s }) { dedentIfClosing(blankOnly: true) }
            if s == " " || s == ";" { dedentIfClosing() }
        }
        keystroke(.typing)
        typing { super.insertText(insertString, replacementRange: replacementRange) }
        completion.typed(dot: insertString as? String == ".")
    }

    /// The accent from a Brazilian keyboard goes through here before becoming a letter, and the
    /// selection it changes is not the cursor moving.
    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        isComposing = true
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        isComposing = false
    }

    // MARK: undo steps

    /// AppKit merges into one step everything typed without a gap in the text, and one ⌘Z would
    /// take away what was written since the file opened. Here the step ends on a new line, on a
    /// pause, when the cursor moves, between typing and deleting, and on a click or a ⌘ shortcut
    /// anywhere in the window, such as Run.
    private func closeUndoStep() {
        lastKeystroke = nil
        breakUndoCoalescing()
    }

    private func keystroke(_ kind: Keystroke) {
        let now = ContinuousClock.now
        if let last = lastKeystroke, last.kind != kind || now - last.at > .seconds(1) { closeUndoStep() }
        lastKeystroke = (kind, now)
    }

    /// A window button doesn't take focus away from the editor, which wouldn't know about the click.
    private func watchClicks(_ on: Bool) {
        clicks.map(NSEvent.removeMonitor)
        clicks = !on ? nil : NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                if event.type != .keyDown || event.modifierFlags.contains(.command) { self?.closeUndoStep() }
            }
            return event
        }
    }

    /// The short code spans in the course text carry non-breaking spaces and the character that
    /// holds the `$` (`MarkdownText.joined`), and no compiler accepts them: pasted here, some turn
    /// back into spaces and the other disappears.
    override func paste(_ sender: Any?) {
        closeUndoStep()
        defer { closeUndoStep() }
        guard isEditable, let text = NSPasteboard.general.string(forType: .string), text.contains(#/[\u{00A0}\u{2060}]/#) else {
            return super.paste(sender)
        }
        insertText(text.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{2060}", with: ""), replacementRange: selectedRange())
    }

    /// ⌥Esc and F5, the macOS shortcuts for completion: with two keyboard layouts, ⌃Space may
    /// belong to the system, which switches from one to the other. Dictionary words are no use for
    /// code.
    override func complete(_ sender: Any?) { completion.request() }

    override func doCommand(by selector: Selector) {
        guard NSStringFromSelector(selector).hasPrefix("delete") else { return super.doCommand(by: selector) }
        keystroke(.deleting)
        typing { super.doCommand(by: selector) }
        completion.typed(dot: false)
    }

    func typing(_ edit: () -> Void) {
        isTyping = true
        edit()
        isTyping = false
    }

    override func didChangeText() {
        super.didChangeText()
        if !isTyping { completion.close() }
    }

    /// The line up to the cursor is just a word that closes a block (`fi`, `done`…), or nothing
    /// before a `}` about to be typed: go back one level.
    private func dedentIfClosing(blankOnly: Bool = false) {
        let ns = string as NSString
        let caret = selectedRange().location
        guard selectedRange().length == 0 else { return }
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: caret - lineRange.location))
        let word = before.trimmingCharacters(in: .whitespaces)
        guard blankOnly ? word.isEmpty : style.closers.contains(word) else { return }
        let lead = before.prefix { $0 == " " || $0 == "\t" }
        let unit = lead.hasSuffix("\t") ? 1 : min(lead.count, spacesPerLevel)
        guard unit > 0 else { return }
        let r = NSRange(location: lineRange.location + lead.count - unit, length: unit)
        if shouldChangeText(in: r, replacementString: "") {
            replaceCharacters(in: r, with: "")
            didChangeText()
        }
    }

    /// ⌘/ comments or uncomments the selected lines.
    @objc func toggleComment(_ sender: Any?) {
        let comment = style.lineComment
        let ns = string as NSString
        let lines = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lines)
        var parts = block.components(separatedBy: "\n")
        let hasTrailingNewline = parts.last == ""
        if hasTrailingNewline { parts.removeLast() }
        let allCommented = parts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix(comment) }
        let changed = parts.map { line -> String in
            if line.trimmingCharacters(in: .whitespaces).isEmpty { return line }
            if allCommented {
                guard let r = line.range(of: comment + " ") ?? line.range(of: comment) else { return line }
                return line.replacingCharacters(in: r, with: "")
            }
            let lead = line.prefix { $0 == " " || $0 == "\t" }
            return lead + comment + " " + line.dropFirst(lead.count)
        }
        let result = changed.joined(separator: "\n") + (hasTrailingNewline ? "\n" : "")
        // Outside Insert mode, a selection would turn on visual mode.
        let commanding = vim.map { !$0.isInserting } ?? false
        replaceLines(lines, with: result, selecting: commanding ? 0 : (result as NSString).length - (hasTrailingNewline ? 1 : 0))
    }

    private func replaceLines(_ lines: NSRange, with result: String, selecting length: Int) {
        guard shouldChangeText(in: lines, replacementString: result) else { return }
        let edit = { [self] in
            replaceCharacters(in: lines, with: result)
            didChangeText()
            setSelectedRange(NSRange(location: lines.location, length: length))
        }
        if let vim { vim.editWithoutTyping(edit) } else { edit() }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // The list's Esc and Enter get here before a sheet's Cancel and default buttons.
        if completion.isOpen, window?.firstResponder === self {
            if flags.contains(.command) { completion.close() } else if completion.handle(event) { return true }
        }
        if flags == .command, event.charactersIgnoringModifiers == "/" {
            toggleComment(nil)
            return true
        }
        if flags == .command, event.keyCode == 36 || event.keyCode == 76, let onRun, window?.firstResponder === self {
            onRun()
            return true
        }
        // With a command half typed, Esc belongs to vim, not to a sheet's Cancel button.
        if event.keyCode == 53, let vim, isEditable, vim.wantsEscape, window?.firstResponder === self { return vim.handle(event) }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if completion.handle(event) { return }
        if let vim, isEditable, vim.handle(event) { return }
        super.keyDown(with: event)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if !isTyping {
            completion.caretMoved()
            if !isComposing { closeUndoStep() }
        }
        if !stillSelecting { vim?.selectionChanged() }
    }

    // The window only changes the first responder after these two: the cursor waits for the next turn.
    override func becomeFirstResponder() -> Bool {
        defer { DispatchQueue.main.async { [weak self] in self?.vim?.refresh() } }
        watchClicks(true)
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        defer { DispatchQueue.main.async { [weak self] in self?.vim?.refresh() } }
        completion.close()
        watchClicks(false)
        return super.resignFirstResponder()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        completion.close()
        if newWindow == nil { watchClicks(false) }
    }

    override func setFrameSize(_ newSize: NSSize) {
        let old = frame.width
        super.setFrameSize(newSize)
        if newSize.width != old { onWidthChange?() }
        vim?.refresh()
    }

    func shiftLines(by delta: Int) {
        let ns = string as NSString
        let lines = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lines)
        var parts = block.components(separatedBy: "\n")
        let hasTrailingNewline = parts.last == ""
        if hasTrailingNewline { parts.removeLast() }
        let changed = parts.map { line -> String in
            if delta > 0 { return line.isEmpty ? line : indent + line }
            if line.hasPrefix("\t") { return String(line.dropFirst()) }
            return String(line.dropFirst(min(spacesPerLevel, line.prefix { $0 == " " }.count)))
        }
        let result = changed.joined(separator: "\n") + (hasTrailingNewline ? "\n" : "")
        replaceLines(lines, with: result, selecting: (result as NSString).length)
    }
}

/// An editor inside something that scrolls (the examples and exercises on a page) must not trap the
/// mouse wheel: vertical scrolling with nothing to scroll here is passed on.
final class PassthroughScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        let vertical = abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX)
        let canScroll = (documentView?.frame.height ?? 0) > contentView.bounds.height + 1
        if vertical, !canScroll {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}

/// Line numbers in the margin, with marked lines in the mark's color and a dot beside them, and the
/// focused line in the accent color. With vim mode, each line can show its distance to the cursor's
/// line, which is the count for a `5j`; the cursor's line keeps its own number, and so do the
/// marked ones, because the error next to the editor says "linha 7".
final class LineNumberGutter: NSView {
    weak var textView: EditorTextView?
    let palette: EditorPalette
    var marks: [Int: LineMark.Severity] = [:]
    var focusLine: Int?
    var isRelative = false {
        didSet { if isRelative != oldValue { needsDisplay = true } }
    }
    /// The code's font size: the numbers follow ⌘+, a bit smaller.
    var textSize: CGFloat = 13 {
        didSet { updateWidth() }
    }

    private lazy var width = widthAnchor.constraint(equalToConstant: 40)

    private var font: NSFont {
        .monospacedDigitSystemFont(ofSize: max(10, textSize * 11 / 13), weight: .regular)
    }

    init(textView: EditorTextView, palette: EditorPalette) {
        self.textView = textView
        self.palette = palette
        super.init(frame: .zero)
        // Since macOS 14 views don't clip their own drawing: the number of a line cut off at the
        // top would spill over whatever is above the editor.
        clipsToBounds = true
        width.isActive = true
        updateWidth()
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSText.didChangeNotification, object: textView)
        // A different width wraps lines elsewhere, and the numbers change height with them.
        textView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.frameDidChangeNotification, object: textView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    /// Redraws when the text scrolls.
    func observe(_ clip: NSClipView) {
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.boundsDidChangeNotification, object: clip)
    }

    @objc private func redraw() { needsDisplay = true }

    /// Three digits, plus the mark's dot on the left and some room on the right.
    private func updateWidth() {
        let digits = NSAttributedString(string: "888", attributes: [.font: font]).size().width
        width.constant = max(40, ceil(digits) + 20)
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    // Same orientation as NSTextView, so line positions apply directly.
    override var isFlipped: Bool { true }

    func number(of line: Int, caretLine: Int?) -> Int {
        guard let caretLine, line != caretLine, line != focusLine, marks[line] == nil else { return line }
        return abs(line - caretLine)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        if let fill = palette.gutter {
            fill.setFill()
            bounds.fill()
        }
        if let edge = palette.gutterEdge {
            edge.setFill()
            NSRect(x: bounds.maxX - 1, y: bounds.minY, width: 1, height: bounds.height).fill()
        }
        let ns = tv.string as NSString
        let glyphs = lm.glyphRange(forBoundingRect: tv.visibleRect, in: tc)
        let chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)

        // Number of the first visible line.
        var line = ns.lineNumber(at: chars.location)
        let caretLine = isRelative ? tv.vim.flatMap { $0.showsCursor ? ns.lineNumber(at: $0.cursor) : nil } : nil
        let font = self.font
        var index = chars.location
        let y0 = convert(NSPoint.zero, from: tv).y + tv.textContainerInset.height

        func draw(_ n: Int, at rectY: CGFloat, height: CGFloat) {
            let markColor = marks[n].map(palette.color)
            let color = markColor ?? (n == focusLine ? palette.accent : n == caretLine ? palette.text : palette.lineNumber)
            let label = NSAttributedString(string: "\(number(of: n, caretLine: caretLine))", attributes: [.font: font, .foregroundColor: color])
            let size = label.size()
            label.draw(at: NSPoint(x: bounds.width - size.width - 8, y: y0 + rectY + (height - size.height) / 2))
            if let markColor {
                markColor.setFill()
                NSBezierPath(ovalIn: NSRect(x: 4, y: y0 + rectY + height / 2 - 3, width: 6, height: 6)).fill()
            }
        }

        while index < NSMaxRange(chars) {
            let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
            let glyph = lm.glyphIndexForCharacter(at: lineRange.location)
            let frag = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            draw(line, at: frag.minY, height: frag.height)
            index = NSMaxRange(lineRange)
            line += 1
        }
        // Empty line at the end of the text.
        if ns.length == 0 || ns.hasSuffix("\n") {
            let frag = lm.extraLineFragmentRect
            if frag.height > 0 { draw(line, at: frag.minY, height: frag.height) }
        }
    }
}

extension NSString {
    /// The line, counting from 1, that holds character `i`.
    func lineNumber(at i: Int) -> Int {
        substring(to: min(i, length)).utf16.reduce(1) { $1 == 10 ? $0 + 1 : $0 }
    }

    /// Range of line `line` (counting from 1), without the line break.
    func rangeOfLine(_ line: Int) -> NSRange? {
        guard line >= 1 else { return nil }
        var current = 1
        var location = 0
        while current < line {
            let r = range(of: "\n", options: [], range: NSRange(location: location, length: length - location))
            if r.location == NSNotFound { return nil }
            location = r.location + 1
            current += 1
        }
        let end = range(of: "\n", options: [], range: NSRange(location: location, length: length - location))
        let stop = end.location == NSNotFound ? length : end.location
        return NSRange(location: location, length: stop - location)
    }
}
