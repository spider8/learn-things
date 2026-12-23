import AppKit
import Carbon.HIToolbox
import LearnCore

/// O autocomplete de um editor: quando a lista abre, o que as teclas fazem com ela e quando fecha.
/// O foco nunca sai do editor, e é ele que entrega as teclas.
@MainActor final class CompletionController: NSObject {
    private unowned let textView: EditorTextView
    var complete: Completer?
    var language: AppLanguage = .en

    private(set) var list: CompletionList?
    private(set) var selected = 0
    private(set) lazy var panel = CompletionPanel { [weak self] in self?.accept($0) }
    /// Como a lista foi pedida, que vale até ela fechar.
    private var requested = false
    /// Onde estava o cursor na última pergunta: em qualquer outro lugar a lista não vale mais.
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

    // MARK: o que acontece no editor

    /// Falso quando a tecla segue para o editor.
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

    /// O pedido do aluno: ⌃Espaço, ou o ⌥Esc e o F5 do sistema.
    func request() { ask(requested: true) }

    /// Depois de cada digitação ou apagar. Colar, desfazer e "Recomeçar" não passam por aqui.
    func typed(dot: Bool) {
        if isOpen { ask(requested: requested) } else if dot { ask(requested: false) }
    }

    func caretMoved() {
        if isOpen, textView.selectedRange() != NSRange(location: caret, length: 0) { close() }
    }

    // MARK: a lista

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
        // Só entra o que falta: assim o ⌘Z devolve `s.ma` com o cursor no fim, e não com `ma` selecionado.
        let typed = (textView.string as NSString).substring(with: list.range)
        let kept = ((typed as NSString).commonPrefix(with: item.insertion, options: .literal) as NSString).length
        let range = NSRange(location: list.range.location + kept, length: list.range.length - kept)
        let rest = (item.insertion as NSString).substring(from: kept)
        // Sem as duas quebras, o ⌘Z levaria junto o que foi digitado antes ou depois.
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

    // MARK: onde ela fica

    /// A linha do cursor na tela, começando na palavra que a lista completa.
    private func place() -> NSRect? {
        guard let list, textView.window != nil else { return nil }
        let line = textView.firstRect(forCharacterRange: NSRange(location: caret, length: 0), actualRange: nil)
        let word = textView.firstRect(forCharacterRange: NSRange(location: list.range.location, length: 0), actualRange: nil)
        // Uma palavra quebrada em duas linhas começa na de cima.
        return abs(word.minY - line.minY) < 1 ? NSRect(x: word.minX, y: line.minY, width: 0, height: line.height) : line
    }

    /// O texto rolou, no editor ou na página em volta dele: a lista vai junto enquanto o cursor aparece.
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
        // Um botão pode receber o clique ou o ⌘↩ sem que o editor saiba nem perca o foco.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                if event.type == .keyDown ? event.modifierFlags.contains(.command) : event.window !== self.panel { self.close() }
            }
            return event
        }
    }

    /// O foco do VoiceOver fica no editor, então a escolha precisa ser dita.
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
