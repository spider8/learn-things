import BrowserCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import WebKit

/// Navegador de bolso: o site de bolso desenhado pelo motor do curso, à esquerda, e pelo WebKit, à
/// direita, na mesma largura. O painel da direita mostra o que o motor fez por dentro.
struct PocketView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(
                title: lang.t("Pocket Browser", "Navegador de bolso"),
                subtitle: lang.t(
                    "The course engine and WebKit, side by side. A click follows a link or inspects an element; Option-click inspects a link.",
                    "O motor do curso e o WebKit, lado a lado. O clique segue um link ou inspeciona um elemento; com Option, inspeciona o link."
                ),
                stacksBelow: 760
            ) { PiecesPicker() }
            AddressBar()
            Notices()
            Group {
                if let page = lab.page {
                    BrowserWebView(lab: lab, html: page.html, generation: lab.generation)
                } else if lab.failure == nil {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.hairline))
            .frame(minHeight: 260)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await lab.loadIfNeeded() }
    }
}

private struct PiecesPicker: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var lab = lab
        Picker(lang.t("Pieces", "Peças"), selection: $lab.myPieces) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .controlSize(stacked ? .small : .regular)
        .help(lang.t("Run the browser with the reference pieces or with the ones you wrote",
                     "Rodar o navegador com as peças de referência ou com as que você escreveu"))
    }
}

/// Voltar, avançar, recarregar e o endereço. A página faz a navegação com as peças: o campo só
/// manda o que foi digitado.
private struct AddressBar: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @FocusState private var editing: Bool

    var body: some View {
        @Bindable var lab = lab
        HStack(spacing: 8) {
            ControlGroup {
                Button { lab.back() } label: { Image(systemName: "chevron.left") }
                    .disabled(!(lab.state?.canBack ?? false))
                    .help(lang.t("Back", "Voltar"))
                    .accessibilityLabel(lang.t("Back", "Voltar"))
                Button { lab.forward() } label: { Image(systemName: "chevron.right") }
                    .disabled(!(lab.state?.canForward ?? false))
                    .help(lang.t("Forward", "Avançar"))
                    .accessibilityLabel(lang.t("Forward", "Avançar"))
            }
            .fixedSize()
            TextField(lang.t("Address", "Endereço"), text: $lab.address)
                .textFieldStyle(.roundedBorder)
                .font(.body.monospaced())
                .focused($editing)
                .onSubmit {
                    lab.go()
                    editing = false
                }
                .accessibilityLabel(lang.t("Address", "Endereço"))
            Button { lab.reloadPage() } label: { Image(systemName: "arrow.clockwise") }
                .help(lang.t("Reload the page with the same pieces", "Recarregar a página com as mesmas peças"))
                .accessibilityLabel(lang.t("Reload", "Recarregar"))
            Button { lab.home() } label: { Image(systemName: "house") }
                .help(lang.t("The Pocket Web's front page", "A capa da Web de bolso"))
                .accessibilityLabel(lang.t("Home", "Início"))
            // Sem diferença nenhuma o botão não tem o que ligar, e apagado ainda parecia ligado.
            let none = lab.state?.diffs?.isEmpty ?? true
            Toggle(isOn: none ? .constant(false) : $lab.showsDifferences) {
                Label(lang.t("Show differences", "Mostrar diferenças"), systemImage: "square.dashed")
                    .labelStyle(.iconOnly)
            }
            .toggleStyle(.button)
            .disabled(none)
            .help(none ? lang.t("There are no differences from WebKit on this page", "Não há diferenças do WebKit nesta página") : lang.t("Outline where the engine and WebKit disagree, on both sides of the page",
                         "Contornar onde o motor e o WebKit discordam, nos dois lados da página"))
        }
    }
}

/// O que o laboratório precisa dizer antes da página: uma peça do aluno que não carregou, uma que
/// lançou exceção, a página que falhou.
private struct Notices: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let failure = lab.failure {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.fail, text: failure)
            }
            if let refused = lab.refused {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.warn, text: lang.t(
                    "\(refused.file).ts did not load, so the browser is using the reference pieces. \(refused.message)",
                    "O \(refused.file).ts não carregou, e o navegador está com as peças de referência. \(refused.message)"))
            } else if lab.myPieces {
                let mine = lab.minePieces.map { lab.course?.checkpoint(id: $0.file.name)?.title ?? $0.file.name }
                note(symbol: "person.fill.checkmark", color: Theme.pass, text: mine.isEmpty
                     ? lang.t("None of your pieces passes every test yet: the browser runs on the reference.",
                              "Nenhuma peça sua passa em todos os testes ainda: o navegador roda na referência.")
                     : lang.t("Your pieces in use: \(mine.joined(separator: ", ")). The rest is the reference.",
                              "Suas peças em uso: \(mine.joined(separator: ", ")). O resto é a referência."))
            }
            if let crash = lab.state?.crash {
                note(symbol: "ladybug.fill", color: Theme.fail, text: crash)
            }
        }
    }

    private func note(symbol: String, color: Color, text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

/// A página do laboratório num `WKWebView`. Ela fala com o app por
/// `webkit.messageHandlers.browser`, e o app com ela por `evaluateJavaScript`.
private struct BrowserWebView: NSViewRepresentable {
    let lab: PocketLab
    let html: String
    let generation: Int

    func makeCoordinator() -> Coordinator { Coordinator(lab: lab) }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(MessageProxy(context.coordinator), name: "browser")
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.allowsMagnification = false
        view.setAccessibilityLabel(lab.t("Pocket Browser", "Navegador de bolso"))
        context.coordinator.attach(view)
        context.coordinator.load(html, generation: generation)
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.lab = lab
        context.coordinator.load(html, generation: generation)
    }

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "browser")
        coordinator.detach()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        var lab: PocketLab
        private weak var view: WKWebView?
        private var loaded = -1

        init(lab: PocketLab) {
            self.lab = lab
        }

        func attach(_ view: WKWebView) {
            self.view = view
            lab.send = { [weak self] js in self?.view?.evaluateJavaScript(js, completionHandler: nil) }
        }

        func detach() {
            lab.send = nil
        }

        func load(_ html: String, generation: Int) {
            guard generation != loaded, let view else { return }
            loaded = generation
            view.loadHTMLString(html, baseURL: nil)
        }

        /// A página não sai de si mesma: os links do site andam pelas peças, dentro dela. O iframe
        /// do WebKit carrega o seu `srcdoc`, e mais nada.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            action.navigationType == .other ? .allow : .cancel
        }

        func received(_ body: Any) {
            if let message = body as? [String: Any] { lab.received(message) }
        }
    }

    /// O `WKUserContentController` segura o handler com força; o proxy evita o ciclo com a vista.
    private final class MessageProxy: NSObject, WKScriptMessageHandler {
        weak var target: Coordinator?

        init(_ target: Coordinator) {
            self.target = target
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            let body = message.body
            MainActor.assumeIsolated { target?.received(body) }
        }
    }
}
