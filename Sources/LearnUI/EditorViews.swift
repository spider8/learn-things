import AppKit
import LearnCore

/// NSTextView com a edição de código que se espera, no estilo da linguagem: Tab insere um nível
/// (quatro espaços no Rust, uma tabulação no Go, dois espaços no shell, no TypeScript e no SQL),
/// Enter mantém o recuo e entra um nível depois de quem abre bloco (`{`, `(`, `then`, `do`), e
/// quem fecha (`}`, `)`, `fi`, `done`) volta um nível quando é digitado no começo da linha.
final class EditorTextView: NSTextView {
    var style = EditingStyle(indent: "    ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true)
    var onRun: (() -> Void)?
    var onAppearanceChange: (() -> Void)?
    var onWidthChange: (() -> Void)?
    /// O modo vim, quando está ligado.
    var vim: VimController?
    private(set) lazy var completion = CompletionController(self)
    /// No meio de uma digitação ou de um apagar. Qualquer outra mudança do texto fecha a lista.
    private(set) var isTyping = false

    /// Digitar e apagar são passos separados do desfazer.
    private enum Keystroke { case typing, deleting }
    private var lastKeystroke: (kind: Keystroke, at: ContinuousClock.Instant)?
    private var clicks: Any?
    private var isComposing = false

    private static let pairs: [String: String] = ["(": ")", "{": "}", "[": "]"]
    private var indent: String { style.indent }
    /// Quantos espaços de quem colou código recuado com espaços valem um nível.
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
            // Entre `{` e o `}` logo depois, o Enter abre uma linha vazia no meio.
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

    /// A linha termina com quem abre bloco: um `{` colado no que vem antes, ou uma palavra inteira
    /// como `then` (e não o fim de `undo`).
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

    /// O acento de um teclado brasileiro passa por aqui antes de virar letra, e a seleção que ele muda não é o cursor
    /// andando.
    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        isComposing = true
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        isComposing = false
    }

    // MARK: os passos do desfazer

    /// O AppKit junta num passo só tudo o que se digita sem buraco no texto, e um ⌘Z levaria o que foi escrito desde
    /// que o arquivo abriu. Aqui o passo acaba numa linha nova, numa pausa, quando o cursor anda, entre digitar e
    /// apagar, e num clique ou atalho com ⌘ em qualquer lugar da janela, como o Executar.
    private func closeUndoStep() {
        lastKeystroke = nil
        breakUndoCoalescing()
    }

    private func keystroke(_ kind: Keystroke) {
        let now = ContinuousClock.now
        if let last = lastKeystroke, last.kind != kind || now - last.at > .seconds(1) { closeUndoStep() }
        lastKeystroke = (kind, now)
    }

    /// Um botão da janela não tira o foco do editor, que não saberia do clique.
    private func watchClicks(_ on: Bool) {
        clicks.map(NSEvent.removeMonitor)
        clicks = !on ? nil : NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                if event.type != .keyDown || event.modifierFlags.contains(.command) { self?.closeUndoStep() }
            }
            return event
        }
    }

    /// Os códigos curtos do texto do curso levam espaços que não quebram e o caractere que segura o `$`
    /// (`MarkdownText.joined`), e nenhum compilador os aceita: colados aqui, uns voltam a ser espaços e o outro some.
    override func paste(_ sender: Any?) {
        closeUndoStep()
        defer { closeUndoStep() }
        guard isEditable, let text = NSPasteboard.general.string(forType: .string), text.contains(#/[\u{00A0}\u{2060}]/#) else {
            return super.paste(sender)
        }
        insertText(text.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{2060}", with: ""), replacementRange: selectedRange())
    }

    /// ⌥Esc e F5, os atalhos do macOS para completar: com dois teclados, o ⌃Espaço pode ser do
    /// sistema, que troca de um para o outro. As palavras do dicionário não servem para código.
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

    /// A linha até o cursor é só uma palavra que fecha um bloco (`fi`, `done`…), ou nada antes de
    /// um `}` que vai ser digitado: volta um nível.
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

    /// ⌘/ comenta ou descomenta as linhas selecionadas.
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
        // Fora do modo Inserir, uma seleção ligaria o modo visual.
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
        // O Esc e o Enter da lista chegam aqui antes dos botões Cancelar e padrão de uma folha.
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
        // Com um comando pela metade, o Esc é do vim, e não do botão Cancelar de uma folha.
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

    // A janela só troca o primeiro respondedor depois destas duas: o cursor espera a volta seguinte.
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

/// Um editor dentro de algo que rola (os exemplos e exercícios de uma página) não deve prender a
/// roda do mouse: rolagem vertical sem nada a rolar aqui segue adiante.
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

/// Números de linha na margem, com as linhas marcadas na cor da marca e um ponto ao lado, e a
/// linha em foco na cor de destaque. Com o modo vim, cada linha pode mostrar a distância até a do
/// cursor, que é a contagem de um `5j`; a do cursor continua com o próprio número, e as marcadas
/// também, porque o erro ao lado do editor diz "linha 7".
final class LineNumberGutter: NSView {
    weak var textView: EditorTextView?
    let palette: EditorPalette
    var marks: [Int: LineMark.Severity] = [:]
    var focusLine: Int?
    var isRelative = false {
        didSet { if isRelative != oldValue { needsDisplay = true } }
    }
    /// O corpo do código: os números acompanham o ⌘+, um pouco menores.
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
        // Desde o macOS 14 as views não recortam o próprio desenho: o número de uma linha cortada
        // no topo escaparia por cima do que está acima do editor.
        clipsToBounds = true
        width.isActive = true
        updateWidth()
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSText.didChangeNotification, object: textView)
        // Outra largura quebra as linhas em outro lugar, e os números mudam de altura com elas.
        textView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.frameDidChangeNotification, object: textView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    /// Redesenha quando o texto rola.
    func observe(_ clip: NSClipView) {
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.boundsDidChangeNotification, object: clip)
    }

    @objc private func redraw() { needsDisplay = true }

    /// Três algarismos, mais o ponto da marca à esquerda e uma folga à direita.
    private func updateWidth() {
        let digits = NSAttributedString(string: "888", attributes: [.font: font]).size().width
        width.constant = max(40, ceil(digits) + 20)
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    // Mesma orientação do NSTextView, para as posições das linhas valerem direto.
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

        // Número da primeira linha visível.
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
        // Linha vazia no fim do texto.
        if ns.length == 0 || ns.hasSuffix("\n") {
            let frag = lm.extraLineFragmentRect
            if frag.height > 0 { draw(line, at: frag.minY, height: frag.height) }
        }
    }
}

extension NSString {
    /// A linha, contando de 1, em que está o caractere `i`.
    func lineNumber(at i: Int) -> Int {
        substring(to: min(i, length)).utf16.reduce(1) { $1 == 10 ? $0 + 1 : $0 }
    }

    /// Faixa da linha `line` (contando de 1), sem a quebra de linha.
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
