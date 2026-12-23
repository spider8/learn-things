import AppKit
import Carbon.HIToolbox
import LearnCore

/// Liga o motor do modo vim a um editor: entrega as teclas, desenha o cursor em bloco e mostra o
/// modo na faixa de baixo.
@MainActor final class VimController: VimText {
    private unowned let textView: EditorTextView
    private let engine = VimEngine()
    private let pasteboard: NSPasteboard
    private let caret: BlockCaret
    private let statusBar: VimStatusBar
    private weak var gutter: LineNumberGutter?
    private let insertionColor: NSColor
    /// As mudanças que saem daqui não voltam como se fossem de fora.
    private var isApplying = false
    /// O acento que espera a letra, numa busca ou depois de um `f`.
    private var deadKey: UInt32 = 0

    init(_ textView: EditorTextView, statusBar: VimStatusBar, gutter: LineNumberGutter?, palette: EditorPalette, pasteboard: NSPasteboard = .general) {
        self.textView = textView
        self.pasteboard = pasteboard
        self.statusBar = statusBar
        self.gutter = gutter
        insertionColor = palette.accent
        caret = BlockCaret(color: palette.accent)
        textView.addSubview(caret)
        statusBar.show(true)
        reset()
    }

    func detach() {
        caret.removeFromSuperview()
        statusBar.show(false)
        gutter?.needsDisplay = true
        textView.insertionPointColor = insertionColor
    }

    func reset() { apply { engine.reset(self) } }

    private func apply(_ f: () -> Void) {
        guard !isApplying else { return }
        isApplying = true
        f()
        isApplying = false
        refresh()
    }

    // MARK: o que acontece no editor

    /// No modo Inserir quem anda é o cursor do editor, e o do motor espera o Esc.
    var cursor: Int { isInserting ? textView.selectedRange().location : engine.cursor }
    var isInserting: Bool { engine.mode == .insert }
    var wantsEscape: Bool { engine.wantsEscape }
    /// Numa página com vários editores, só o que tem o foco mostra o cursor e a numeração a partir dele.
    var showsCursor: Bool { isFocused || !statusBar.isQuiet }
    private var isFocused: Bool { textView.window?.firstResponder === textView }

    /// Falso quando a tecla segue para o editor.
    func handle(_ e: NSEvent) -> Bool {
        if e.modifierFlags.contains(.command) || textView.hasMarkedText() { return false }
        if !isInserting, e.keyCode == kVK_Tab {
            if e.modifierFlags.contains(.shift) { textView.window?.selectPreviousKeyView(textView) } else { textView.window?.selectNextKeyView(textView) }
            return true
        }
        // O ⌥Esc abre o autocomplete, e só no modo Inserir.
        if e.keyCode == kVK_Escape, e.modifierFlags.contains(.option), textView.completion.complete != nil { return !isInserting }
        guard let k = translate(e) else { return !isInserting }
        return deliver(k)
    }

    private func deliver(_ k: VimKey) -> Bool {
        var handled = false
        apply { handled = engine.handle(k, self) }
        if handled { textView.scrollRangeToVisible(NSRange(location: cursor, length: 0)) }
        return handled
    }

    /// ⌘/ e o recuo de linhas mexem no texto sem que ninguém o tenha digitado: o `.` não os repete.
    func editWithoutTyping(_ edit: () -> Void) {
        guard isInserting, !isApplying else { return edit() }
        apply { engine.resumeInsertion(self, after: edit) }
    }

    /// O texto inteiro vai ser trocado: o que se digitava acaba aqui.
    func leaveInsert() {
        if isInserting { _ = deliver(.esc) }
    }

    /// Chamado a cada mudança do texto, também as de ⌘V, ⌘Z e "Recomeçar".
    func textChanged() {
        let u = textView.undoManager
        apply { engine.textChangedOutside(self, undoing: u?.isUndoing == true || u?.isRedoing == true); engine.selectionChangedOutside(self) }
    }

    func selectionChanged() {
        guard !isApplying, !(isInserting && (textView.isTyping || textView.hasMarkedText())), textView.textStorage?.editedMask.isEmpty != false else { return }
        let u = textView.undoManager
        apply {
            // O ⌘Z seleciona o que trouxe de volta, e isso não é um pedido do modo visual.
            if !isInserting, u?.isUndoing == true || u?.isRedoing == true { selection.length = 0 }
            engine.selectionChangedOutside(self)
        }
    }

    // MARK: VimText

    var text: NSString { textView.string as NSString }
    var selection: NSRange {
        get { textView.selectedRange() }
        set { textView.setSelectedRange(newValue) }
    }
    var clipboard: String? {
        get { pasteboard.string(forType: .string) }
        set {
            pasteboard.clearContents()
            if let newValue { pasteboard.setString(newValue, forType: .string) }
        }
    }

    var halfPage: Int {
        guard let font = textView.font, let lm = textView.layoutManager else { return 10 }
        return max(1, Int(textView.visibleRect.height / lm.defaultLineHeight(for: font) / 2))
    }

    func replace(_ r: NSRange, with s: String) {
        guard textView.shouldChangeText(in: r, replacementString: s) else { return }
        textView.replaceCharacters(in: r, with: s)
        textView.didChangeText()
        textView.setSelectedRange(NSRange(location: r.location + (s as NSString).length, length: 0))
    }
    func insertLineBreak() { textView.insertNewline(nil) }
    func shift(_ lines: NSRange, levels: Int) {
        for _ in 0..<abs(levels) {
            textView.setSelectedRange(NSRange(location: lines.location, length: lines.length))
            textView.shiftLines(by: levels.signum())
        }
    }
    func closeUndoGroup() { textView.breakUndoCoalescing() }
    func undo(to s: String?) { step(to: s, { $0.canUndo }, { $0.undo() }) }
    func redo(to s: String?) { step(to: s, { $0.canRedo }, { $0.redo() }) }

    private func step(to s: String?, _ can: (UndoManager) -> Bool, _ perform: (UndoManager) -> Void) {
        guard let u = textView.undoManager else { return }
        closeUndoGroup()
        guard let s else { if can(u) { perform(u) }; return }
        while textView.string != s, can(u) { perform(u) }
        // Os passos do sistema podem não parar onde os do vim param.
        if textView.string != s { replace(NSRange(location: 0, length: text.length), with: s) }
    }

    // MARK: teclado

    private func translate(_ e: NSEvent) -> VimKey? {
        switch Int(e.keyCode) {
        case kVK_Escape: return .esc
        case kVK_Return, kVK_ANSI_KeypadEnter: return isInserting ? nil : .enter
        case kVK_Delete: return isInserting ? nil : .delete
        case kVK_ForwardDelete: return isInserting ? nil : .character("x")
        case kVK_LeftArrow: return isInserting ? nil : .left
        case kVK_RightArrow: return isInserting ? nil : .right
        case kVK_UpArrow: return isInserting ? nil : .up
        case kVK_DownArrow: return isInserting ? nil : .down
        case kVK_Home: return isInserting ? nil : .home
        case kVK_End: return isInserting ? nil : .end
        case kVK_PageUp: return isInserting ? nil : .ctrl("b")
        case kVK_PageDown: return isInserting ? nil : .ctrl("f")
        default: break
        }
        if e.modifierFlags.contains(.control) {
            guard let v = e.characters?.unicodeScalars.first?.value else { return nil }
            if v == 27 { return .esc }
            let character = v < 27 ? UnicodeScalar(v + 96).map(Character.init) : e.charactersIgnoringModifiers?.lowercased().first
            return character.map { .ctrl($0) }
        }
        if isInserting { return nil }
        if deadKey == 0, let c = e.characters?.first {
            // As teclas de função chegam como caracteres de uso privado.
            return c.unicodeScalars.first.map { 0xF700...0xF8FF ~= $0.value } == true ? nil : .character(c)
        }
        return withDeadKey(e)
    }

    /// Num teclado em que `^ ~ ' "` esperam a letra seguinte, o comando vale na hora; numa busca,
    /// o acento se junta à letra como em qualquer lugar.
    private func withDeadKey(_ e: NSEvent) -> VimKey? {
        if !engine.awaitsText { deadKey = 0 }
        guard let s = Self.characters(of: e, deadKey: &deadKey, composing: engine.awaitsText), let c = s.first else { return nil }
        return .character(engine.awaitsText ? c : ["\u{2C6}": "^", "\u{2DC}": "~", "\u{B4}": "'", "\u{A8}": "\""][c] ?? c)
    }

    private static func characters(of e: NSEvent, deadKey: inout UInt32, composing: Bool) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let p = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return e.characters }
        let data = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data
        var modifiers: UInt32 = 0
        if e.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey >> 8) }
        if e.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey >> 8) }
        if e.modifierFlags.contains(.capsLock) { modifiers |= UInt32(alphaLock >> 8) }
        var output = [UniChar](repeating: 0, count: 8), n = 0
        let status = data.withUnsafeBytes { b in
            UCKeyTranslate(b.bindMemory(to: UCKeyboardLayout.self).baseAddress!, e.keyCode, UInt16(kUCKeyActionDown), modifiers, UInt32(LMGetKbdType()),
                           composing ? 0 : OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKey, output.count, &n, &output)
        }
        return status == noErr && n > 0 ? String(utf16CodeUnits: output, count: n) : nil
    }

    // MARK: o que se vê

    func refresh() {
        if !isInserting { textView.completion.close() }
        statusBar.show(engine, focused: isFocused)
        gutter?.needsDisplay = true
        textView.insertionPointColor = isInserting ? insertionColor : .clear
        caret.isHidden = isInserting || !showsCursor
        caret.isFilled = isFocused
        if !caret.isHidden { placeCaret() }
    }

    private func placeCaret() {
        guard let lm = textView.layoutManager, let tc = textView.textContainer, let font = textView.font else { return }
        let s = text, i = min(engine.cursor, s.length), width = (" " as NSString).size(withAttributes: [.font: font]).width
        var r: NSRect, baseline: CGFloat?, c = ""
        if s.length == 0 || i == s.length && s.character(at: i - 1) == 10 {
            lm.ensureLayout(for: tc)
            r = lm.extraLineFragmentRect
            r.origin.x += tc.lineFragmentPadding
            r.size.width = width
        } else {
            let pastEnd = i == s.length
            let glyphs = s.rangeOfComposedCharacterSequence(at: pastEnd ? i - 1 : i)
            let g = lm.glyphRange(forCharacterRange: glyphs, actualCharacterRange: nil)
            let line = lm.lineFragmentRect(forGlyphAt: g.location, effectiveRange: nil)
            r = lm.boundingRect(forGlyphRange: g, in: tc)
            c = pastEnd ? "" : s.substring(with: glyphs)
            if pastEnd { r.origin.x = r.maxX; r.size.width = width }
            if c == "\n" { c = ""; r.origin.x = line.minX + lm.location(forGlyphAt: g.location).x; r.size.width = width }
            if c == "\t" { c = ""; r.origin.x = r.maxX - width; r.size.width = width }
            r.origin.y = line.minY
            r.size.height = line.height
            baseline = lm.location(forGlyphAt: g.location).y
        }
        let o = textView.textContainerOrigin
        caret.frame = r.offsetBy(dx: o.x, dy: o.y)
        caret.glyph = c
        caret.baseline = baseline ?? 0
        caret.font = i < s.length ? textView.textStorage?.attribute(.font, at: i, effectiveRange: nil) as? NSFont ?? font : font
        caret.needsDisplay = true
    }
}
