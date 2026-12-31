import LearnCore
import WebKit

/// The editor page in a `WKWebView`. It belongs to the lab, not to the screen: leaving the pocket
/// editor and coming back finds the same text, the same undo and the same registers. Keys go
/// straight to the page; those with Command it lets through, and the app's menus keep working. The
/// page talks to the app through `webkit.messageHandlers.editor`, and the app to it through
/// `evaluateJavaScript`.
@MainActor
final class EditorWebPage: NSObject, WKNavigationDelegate {
    let view: WKWebView
    private weak var lab: PocketLab?
    private var ready = false
    private var fontSize: CGFloat = 0

    init(lab: PocketLab) {
        self.lab = lab
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        configuration.userContentController.add(MessageProxy(self), name: "editor")
        view.navigationDelegate = self
        view.allowsMagnification = false
    }

    func load(_ html: String) {
        ready = false
        view.loadHTMLString(html, baseURL: nil)
    }

    func setFontSize(_ size: CGFloat) {
        guard size != fontSize else { return }
        fontSize = size
        if ready { applyFontSize() }
    }

    private func applyFontSize() { run("__page.setSize(\(Int(fontSize.rounded())))") }

    func run(_ js: String) {
        view.evaluateJavaScript(js, completionHandler: nil)
    }

    /// The current text. The request joins the page's queue already in this call, before whatever
    /// comes after.
    func text(_ done: @escaping (String?) -> Void) {
        view.evaluateJavaScript("__page.content()") { value, _ in done(value as? String) }
    }

    /// The whole editor (text, cursor, undo, register), for `__page.restore`.
    func session(_ done: @escaping (String?) -> Void) {
        view.evaluateJavaScript("__page.save()") { value, _ in done(value as? String) }
    }

    func focus() {
        guard ready, let window = view.window else { return }
        window.makeFirstResponder(view)
        run("__page.focus()")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ready = true
        if fontSize > 0 { applyFontSize() }
        lab?.pageLoaded()
        focus()
    }

    /// The page doesn't navigate away from itself: a link the learner writes doesn't take the lab away.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        action.navigationType == .other ? .allow : .cancel
    }

    /// `WKUserContentController` holds the handler strongly; the proxy avoids the cycle with the page.
    private final class MessageProxy: NSObject, WKScriptMessageHandler {
        weak var target: EditorWebPage?

        init(_ target: EditorWebPage) {
            self.target = target
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            let body = message.body
            MainActor.assumeIsolated {
                if let message = body as? [String: Any] { target?.lab?.received(message) }
            }
        }
    }
}
