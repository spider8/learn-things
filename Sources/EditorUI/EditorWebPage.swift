import LearnCore
import WebKit

/// A página do editor num `WKWebView`. É do laboratório, e não da tela: sair do Editor de bolso e
/// voltar encontra o mesmo texto, o mesmo desfazer e os mesmos registros. As teclas vão direto para a
/// página; as com Command ela deixa passar, e os menus do app seguem funcionando. A página fala com o
/// app por `webkit.messageHandlers.editor`, e o app com ela por `evaluateJavaScript`.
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

    /// O texto de agora. O pedido entra na fila da página já nesta chamada, antes do que vier depois.
    func text(_ done: @escaping (String?) -> Void) {
        view.evaluateJavaScript("__page.content()") { value, _ in done(value as? String) }
    }

    /// O editor inteiro (texto, cursor, desfazer, registrador), para o `__page.restore`.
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

    /// A página não sai de si mesma: um link que o aluno escreva não leva o laboratório embora.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        action.navigationType == .other ? .allow : .cancel
    }

    /// O `WKUserContentController` segura o handler com força; o proxy evita o ciclo com a página.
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
