import AppKit

/// A janela em que os testes montam uma tela, longe da vista de quem está usando o Mac. Uma `NSWindow` com barra de título
/// não serve: o macOS a puxa para dentro do monitor, e o `close` dela espera uma animação que, sem o laço do app, não
/// acaba. Uma rodada dos testes deixou 679 delas à vista.
@MainActor public final class OffscreenWindow: NSWindow {
    public init(_ size: NSSize, styleMask: NSWindow.StyleMask = [.titled, .resizable]) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: styleMask, backing: .buffered, defer: false)
        // Depois de criada: o lugar pedido na criação é o que o macOS corrige para dentro do monitor.
        setFrameOrigin(NSPoint(x: -6000, y: 0))
        isReleasedWhenClosed = false
        animationBehavior = .none
        // O Mission Control mostra também as janelas que estão fora do monitor, menos as passageiras.
        collectionBehavior = [.transient, .ignoresCycle]
    }

    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    public override func close() {
        contentView = nil
        orderOut(nil)
        super.close()
    }
}
