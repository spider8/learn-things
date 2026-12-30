import AppKit

/// O texto que se seleciona na tela é o desenhado, com a cola do `LineGlue`, e no Terminal um `$(ls)` com ela é erro de
/// sintaxe. O SwiftUI não deixa trocar o que ele copia. Mas o ⌘C, o Editar › Copiar e o clique direito são todos
/// comandos de menu, e o menu avisa depois de cada um: é aí que a cola sai.
@MainActor public final class CleanCopy: NSObject {
    private let pasteboard: NSPasteboard

    public init(_ pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(menuSent), name: NSMenu.didSendActionNotification, object: nil)
    }

    @objc private func menuSent(_ note: Notification) {
        guard (note.userInfo?["MenuItem"] as? NSMenuItem)?.action == #selector(NSText.copy(_:)) else { return }
        // Num campo de texto, o que se copia é o que o aluno escreveu.
        if !(NSApplication.shared.keyWindow?.firstResponder is NSTextView) { LineGlue.loosen(pasteboard) }
    }
}
