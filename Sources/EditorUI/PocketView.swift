import EditorCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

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
                        if lab.page != nil {
                            EditorWebView(page: lab.web, label: lang.t("Editor", "Editor"), fontSize: 15 * min(scale, 1.6))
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
    @State private var confirmingSample = false
    @State private var showingCommands = false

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
            .accessibilityLabel(lang.t("Buffer", "Buffer"))
            .help(lang.t("The structure that keeps the text: the side panel shows it inside",
                         "A estrutura que guarda o texto: o painel ao lado a mostra por dentro"))
            Button { showingCommands = true } label: { Image(systemName: "keyboard") }
                .accessibilityLabel(lang.t("Commands", "Comandos"))
                .help(lang.t("The commands this editor understands", "Os comandos que este editor entende"))
                .popover(isPresented: $showingCommands, arrowEdge: .bottom) { CommandList() }
            Menu {
                Button(lang.t("Final Challenge", "Desafio final")) { lab.startChallenge() }
                Divider()
                Button(lang.t("Open Text File…", "Abrir arquivo de texto…")) { lab.openFile() }
                Button(lang.t("Export Page…", "Exportar página…")) { Task { await lab.exportPage() } }
                Divider()
                Button(lang.t("Back to the Sample Text…", "Voltar ao texto de exemplo…"), role: .destructive) { confirmingSample = true }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(lang.t("More", "Mais"))
            .help(lang.t("Open a copy of a text file, export the editor as a web page, or go back to the sample text",
                         "Abrir uma cópia de um arquivo de texto, exportar o editor como página da web, ou voltar ao texto de exemplo"))
            .confirmationDialog(lang.t("Go back to the sample text?", "Voltar ao texto de exemplo?"), isPresented: $confirmingSample) {
                Button(lang.t("Delete My Text", "Apagar o meu texto"), role: .destructive) { lab.resetText() }
            } message: {
                Text(lang.t("The text in the editor and the one saved with :w are deleted. This cannot be undone.",
                            "O texto do editor e o gravado com :w são apagados. Não dá para desfazer."))
            }
        }
    }
}

/// Os comandos do editor. O que não está aqui, a linha de status recusa pelo nome.
struct CommandList: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(EditorCommands.groups(lang)) { group in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(group.title)
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                        ForEach(group.commands) { command in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(command.keys)
                                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospaced())
                                Text(command.does)
                                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                                    .foregroundStyle(Theme.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                Text(lang.t("A number before a command repeats it: 3w, 2dd, d2w. There is no search, no Visual mode and no macros.",
                            "Um número antes de um comando o repete: 3w, 2dd, d2w. Não há busca, modo Visual nem macros."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
            }
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .frame(width: 360, height: 440)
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
                let mine = lab.minePieces.map { lab.course?.checkpoint(id: $0.file.name)?.title ?? $0.file.name }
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

/// O lugar da página do laboratório na tela.
private struct EditorWebView: NSViewRepresentable {
    let page: EditorWebPage
    let label: String
    let fontSize: CGFloat

    func makeNSView(context: Context) -> Host { Host() }

    func updateNSView(_ host: Host, context: Context) {
        page.view.setAccessibilityLabel(label)
        page.setFontSize(fontSize)
        host.show(page)
    }

    final class Host: NSView {
        private weak var page: EditorWebPage?

        func show(_ page: EditorWebPage) {
            guard page.view.superview !== self else { return }
            self.page = page
            page.view.frame = bounds
            page.view.autoresizingMask = [.width, .height]
            addSubview(page.view)
            page.focus()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            page?.focus()
        }
    }
}
