import EditorCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import WebKit

/// Editor de bolso: o editor que o curso monta, numa página do WebKit, com as peças de referência
/// ou as do aluno. O painel da direita mostra o que acontece por dentro a cada tecla.
struct PocketView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        // A rolagem só aparece quando o desafio e o editor não cabem. Fora dela, a altura mínima dos
        // textos do desafio passava da janela.
        GeometryReader { space in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(
                        title: lang.t("Pocket Editor", "Editor de bolso"),
                        subtitle: lang.t(
                            "A Vim-like editor built from the course's pieces. Click it and type: Esc, i, dw, ci\", u, the dot.",
                            "Um editor como o Vim, montado com as peças do curso. Clique nele e digite: Esc, i, dw, ci\", u, o ponto."
                        ),
                        stacksBelow: 760
                    ) { PocketControls() }
                    Notices()
                    ChallengeCard()
                    Group {
                        if let page = lab.page {
                            EditorWebView(lab: lab, html: page.html, generation: lab.generation, fontSize: 15 * min(scale, 1.6))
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
                .frame(maxWidth: Theme.labMaxWidth)
                .frame(maxWidth: .infinity, minHeight: space.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .task { await lab.loadIfNeeded() }
    }
}

struct PocketControls: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var lab = lab
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content($lab.myPieces, $lab.buffer) }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) { content($lab.myPieces, $lab.buffer) }
        }
        .controlSize(stacked ? .small : .regular)
    }

    @ViewBuilder private func content(_ mine: Binding<Bool>, _ buffer: Binding<PocketLab.Buffer>) -> some View {
        Picker(lang.t("Pieces", "Peças"), selection: mine) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lang.t("Run the editor with the reference pieces or with the ones you wrote",
                     "Rodar o editor com as peças de referência ou com as que você escreveu"))
        HStack(spacing: 8) {
            Picker(lang.t("Buffer", "Buffer"), selection: buffer) {
                ForEach(PocketLab.Buffer.allCases, id: \.self) { kind in
                    Text(kind.title(lang)).tag(kind)
                }
            }
            .fixedSize()
            .help(lang.t("The structure that keeps the text: the side panel shows it inside",
                         "A estrutura que guarda o texto: o painel ao lado a mostra por dentro"))
            Menu {
                Button(lang.t("Final Challenge", "Desafio final")) { lab.startChallenge() }
                Divider()
                Button(lang.t("Open Text File…", "Abrir arquivo de texto…")) { lab.openFile() }
                Button(lang.t("Export Page…", "Exportar página…")) { Task { await lab.exportPage() } }
                Divider()
                Button(lang.t("Back to the Sample Text", "Voltar ao texto de exemplo"), role: .destructive) { lab.resetText() }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(lang.t("More", "Mais"))
            .help(lang.t("Open a copy of a text file, export the editor as a web page, or go back to the sample text",
                         "Abrir uma cópia de um arquivo de texto, exportar o editor como página da web, ou voltar ao texto de exemplo"))
        }
    }
}

extension PocketLab.Buffer {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .lines: language.t("Lines", "Linhas")
        case .gap: language.t("Gap buffer", "Gap buffer")
        case .pieces: language.t("Piece table", "Piece table")
        }
    }
}

/// O que o laboratório precisa dizer antes do editor: uma peça do aluno que não carregou, uma
/// que lançou exceção numa tecla, a página que falhou, o texto gravado.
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
                    "\(refused.file).ts did not load, so the editor is using the reference pieces. \(refused.message)",
                    "O \(refused.file).ts não carregou, e o editor está com as peças de referência. \(refused.message)"))
            } else if lab.myPieces {
                let mine = lab.minePieces.map(\.file.name)
                note(symbol: "person.fill.checkmark", color: Theme.pass, text: mine.isEmpty
                     ? lang.t("None of your pieces passes every test yet: the editor runs on the reference.",
                              "Nenhuma peça sua passa em todos os testes ainda: o editor roda na referência.")
                     : lang.t("Your pieces in use: \(mine.joined(separator: ", ")). The rest is the reference.",
                              "Suas peças em uso: \(mine.joined(separator: ", ")). O resto é a referência."))
            }
            if let error = lab.state?.error {
                note(symbol: "ladybug.fill", color: Theme.fail, text: lang.t(
                    "A piece threw on the last key: \(error)", "Uma peça lançou exceção na última tecla: \(error)"))
            }
            if let saved = lab.savedNote {
                note(symbol: "checkmark.circle.fill", color: Theme.pass, text: saved)
            }
        }
    }

    private func note(symbol: String, color: Color, text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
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

/// A página do editor num `WKWebView`. As teclas vão direto para a página; as com Command ela
/// deixa passar, e os menus do app seguem funcionando. A página fala com o app por
/// `webkit.messageHandlers.editor`, e o app com ela por `evaluateJavaScript`.
private struct EditorWebView: NSViewRepresentable {
    let lab: PocketLab
    let html: String
    let generation: Int
    let fontSize: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(lab: lab) }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(MessageProxy(context.coordinator), name: "editor")
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.allowsMagnification = false
        view.setAccessibilityLabel(lab.t("Editor", "Editor"))
        context.coordinator.attach(view)
        context.coordinator.load(html, generation: generation, fontSize: fontSize)
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.lab = lab
        context.coordinator.load(html, generation: generation, fontSize: fontSize)
        context.coordinator.setFontSize(fontSize)
    }

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "editor")
        coordinator.detach()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        var lab: PocketLab
        private weak var view: WKWebView?
        private var loaded = -1
        private var fontSize: CGFloat = 0
        private var ready = false

        init(lab: PocketLab) {
            self.lab = lab
        }

        func attach(_ view: WKWebView) {
            self.view = view
            lab.send = { [weak self] js in self?.run(js) }
            lab.textProvider = { [weak self] in await self?.text() }
        }

        func detach() {
            lab.send = nil
            lab.textProvider = nil
        }

        func load(_ html: String, generation: Int, fontSize: CGFloat) {
            guard generation != loaded, let view else { return }
            loaded = generation
            ready = false
            self.fontSize = fontSize
            view.loadHTMLString(html, baseURL: nil)
        }

        func setFontSize(_ size: CGFloat) {
            guard size != fontSize else { return }
            fontSize = size
            if ready { run("__page.setSize(\(Int(size.rounded())))") }
        }

        private func run(_ js: String) {
            view?.evaluateJavaScript(js, completionHandler: nil)
        }

        private func text() async -> String? {
            guard let view, ready else { return nil }
            return await withCheckedContinuation { continuation in
                view.evaluateJavaScript("__page.content()") { value, _ in
                    continuation.resume(returning: value as? String)
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            run("__page.setSize(\(Int(fontSize.rounded())))")
            lab.pageLoaded()
            webView.window?.makeFirstResponder(webView)
            run("__page.focus()")
        }

        /// A página não sai de si mesma: um link que o aluno escreva não leva o laboratório embora.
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
