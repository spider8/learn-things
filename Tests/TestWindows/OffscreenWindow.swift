import AppKit

/// The window in which the tests build a screen, out of sight of whoever is using the Mac. An
/// `NSWindow` with a title bar doesn't work: macOS pulls it inside the monitor, and its `close`
/// waits for an animation that, without the app's loop, never ends. One test run left 679 of them
/// in view.
@MainActor public final class OffscreenWindow: NSWindow {
    public init(_ size: NSSize, styleMask: NSWindow.StyleMask = [.titled, .resizable]) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: styleMask, backing: .buffered, defer: false)
        // After creation: the position requested at creation is what macOS corrects to inside the monitor.
        setFrameOrigin(NSPoint(x: -6000, y: 0))
        isReleasedWhenClosed = false
        animationBehavior = .none
        // Mission Control also shows the windows that are off the monitor, except the transient ones.
        collectionBehavior = [.transient, .ignoresCycle]
    }

    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    public override func close() {
        contentView = nil
        orderOut(nil)
        super.close()
    }
}
