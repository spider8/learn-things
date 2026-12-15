import LearnCore
import LearnUI
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 0

    var body: some View {
        // A Visão geral ocupa a janela toda, como no app de referência: sem painel e sem barra
        // de navegação sobre a imagem. A preferência do painel não muda por isso.
        let lang = app.language
        let overview = nav.route == .overview
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
                .safeAreaInset(edge: .bottom, spacing: 0) { DatabaseBanner() }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total
        // nativa, com a sua parte da barra de ferramentas por cima.
        // Na Visão geral o painel some sem que a preferência mude: o SwiftUI devolve `false` ao
        // binding nessa hora, e gravá-lo deixava o painel fechado em todas as outras telas. A
        // rota é lida na hora: quem recebe o `false` é o binding criado antes da troca de tela.
        .inspector(isPresented: Binding(get: { showInspector && !overview }, set: { if nav.route != .overview { showInspector = $0 } })) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    if !overview {
                        ToolbarSpacer(.flexible)
                        ToolbarItemGroup(placement: .primaryAction) {
                            if case .chapter(let id) = nav.route { ReadToggle(chapter: id) }
                            InspectorToggle(isPresented: $showInspector, language: app.language)
                        }
                    }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .focusedSceneValue(\.hasInspector, !overview)
        .toolbar {
            if !overview {
                ToolbarItemGroup(placement: .navigation) {
                    Button { nav.goBack() } label: { Label(lang.t("Back", "Voltar"), systemImage: "chevron.left") }
                        .disabled(!nav.canGoBack)
                        .help(lang.t("Back (⌘[)", "Voltar (⌘[)"))
                    Button { nav.goForward() } label: { Label(lang.t("Forward", "Avançar"), systemImage: "chevron.right") }
                        .disabled(!nav.canGoForward)
                        .help(lang.t("Forward (⌘])", "Avançar (⌘])"))
                }
                let limit = breadcrumbLimit
                let compact = isCompactBreadcrumb
                ToolbarItem(placement: .navigation) {
                    CappedWidthLayout(limit: limit) {
                        Breadcrumb(route: nav.route, compact: compact)
                    }
                    .id(Int(limit) * 2 + (compact ? 1 : 0))
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        // Na Visão geral a barra fica invisível para o hero ir até o topo sem a faixa fosca;
        // nas outras telas o sistema mantém o fundo e o efeito de borda da rolagem.
        .toolbarBackgroundVisibility(overview ? .hidden : .automatic, for: .windowToolbar)
        .confirmationDialog(lang.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingProgressReset) {
            Button(lang.t("Reset", "Zerar"), role: .destructive) {
                nav.go(.overview)
                app.resetProgress()
            }
        } message: {
            Text(lang.t(
                "This deletes your SQL progress in both Portuguese and English: the code you wrote in exercises and examples, passed tests, viewed hints, quiz answers, read chapters, recent screens, and editor text. The loja database stays intact. This cannot be undone.",
                "Isso apaga o progresso de SQL em português e inglês: o código que você escreveu nos exercícios e exemplos, os testes passados, as dicas vistas, as respostas das perguntas, os capítulos lidos, as telas recentes e o texto do editor. O banco loja permanece intacto. Não dá para desfazer."
            ))
        }
        .confirmationDialog(lang.t("Reset the loja database?", "Restaurar o banco loja?"), isPresented: Bindable(app).confirmingStoreReset) {
            Button(lang.t("Reset", "Restaurar"), role: .destructive) { Task { try? await app.db.resetStore() } }
        } message: {
            Text(lang.t(
                "Everything committed to the loja database will be discarded and restored to its original state. Your progress in the guide stays intact.",
                "Tudo o que foi gravado com COMMIT no banco loja é descartado e ele volta ao estado original. Seu progresso no guia continua."
            ))
        }
    }

    /// Teto de largura do caminho em degraus de 20 pt, reservando espaço para os botões de
    /// ação dos exercícios para que "Testar" nunca vá para o menu de sobra (»).
    private var breadcrumbLimit: CGFloat {
        let width = detailWidth > 0 ? detailWidth : 560
        let raw: CGFloat = if case .exercise = nav.route {
            min(360, max(120, width - 360))
        } else {
            min(520, max(200, width - 200))
        }
        return (raw / 20).rounded(.down) * 20
    }

    private var isCompactBreadcrumb: Bool {
        if case .exercise = nav.route { return detailWidth < 760 }
        return detailWidth < 540
    }
}

/// O ✓ ao lado do botão do painel: marca o capítulo como lido, como no app de referência.
private struct ReadToggle: View {
    @Environment(CourseModel.self) private var app
    let chapter: String

    var body: some View {
        let lang = app.language
        let read = app.progress.state.visitedChapters.contains(chapter)
        Button { app.setChapterRead(chapter, !read) } label: {
            Label(read ? lang.t("Mark as unread", "Marcar como não lido") : lang.t("Mark as read", "Marcar como lido"), systemImage: "checkmark.circle")
                .symbolVariant(read ? .fill : .none)
                .foregroundStyle(read ? Theme.pass : .primary)
        }
        .labelStyle(.iconOnly)
        .help(read ? lang.t("Read. Click to mark as unread", "Lido. Clique para marcar como não lido") : lang.t("Mark as read", "Marcar como lido"))
    }
}

/// Na largura mínima o caminho cede espaço com reticências para nunca empurrar "Testar" ao menu ».
private struct Breadcrumb: View {
    @Environment(CourseModel.self) private var app
    let route: Route
    let compact: Bool

    var body: some View {
        let lang = app.language
        let parts = compact ? [] : app.sectionParts(of: route)
        HStack(spacing: 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .foregroundStyle(Theme.secondary)
                    .truncationMode(.tail)
                Image(systemName: "chevron.compact.right")
                    .foregroundStyle(Theme.tertiary)
                    .accessibilityHidden(true)
            }
            Text(app.title(of: route))
                .fontWeight(.semibold)
                .truncationMode(.tail)
                .layoutPriority(1)
            if let position = app.catalog.position(of: route) {
                Text(lang.t("\(position.index) of \(position.count)", "\(position.index) de \(position.count)"))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                    .fixedSize()
                    .padding(.leading, 4)
            }
        }
        .font(.body)
        .lineLimit(1)
        .padding(.horizontal, 6)
    }
}

/// Faixa encaixada no rodapé enquanto o banco sobe pela primeira vez ou quando falha, reservando
/// espaço sem cobrir botões nem texto do conteúdo.
private struct DatabaseBanner: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let lang = app.language
        switch app.db.status {
        case .ready:
            EmptyView()
        case .starting(let step, let fraction):
            VStack(spacing: 0) {
                Divider().overlay(Theme.hairline)
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(value: fraction, total: 1, tint: Theme.link)
                        .frame(width: 120)
                    Text(step)
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .accessibilityElement(children: .combine)
        case .failed(let message):
            // Falta instalar ou reabrir é um passo a dar, em laranja; o resto é erro de verdade.
            let db = app.db
            let pending = db.failureCommand != nil || db.needsRelaunch
            let tint = pending ? Theme.warn : Theme.fail
            VStack(spacing: 0) {
                Divider().overlay(Theme.hairline)
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(title, systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .foregroundStyle(tint)
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                            .textSelection(.enabled)
                            .lineLimit(3)
                    }
                    Spacer(minLength: 12)
                    if let command = db.failureCommand {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(command, forType: .string)
                        } label: { Label(lang.t("Copy the Command", "Copiar o comando"), systemImage: "doc.on.doc") }
                            .help(command)
                    }
                    if db.needsRelaunch {
                        Button(lang.t("Reopen the App", "Reabrir o app")) { AppRelaunch.relaunch() }
                            .buttonStyle(.borderedProminent)
                    } else {
                        Button(lang.t("Try Again", "Tentar de novo")) { Task { await db.start() } }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(tint.opacity(0.08))
                .background(.bar)
            }
        }
    }

    private var title: String {
        let lang = app.language
        if app.db.needsRelaunch { return lang.t("PostgreSQL is installed", "O PostgreSQL já está instalado") }
        if app.db.failureCommand != nil { return lang.t("PostgreSQL isn't installed", "O PostgreSQL não está instalado") }
        return lang.t("PostgreSQL failed to start", "O PostgreSQL não subiu")
    }
}

struct DetailView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .overview:
            OverviewView()
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) {
                ChapterView(chapter: chapter).id("\(app.language.rawValue):\(id)")
            }
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) {
                ExerciseView(session: app.session(for: ex)).id("\(app.language.rawValue):\(id)")
            }
        case .editor:
            QueryEditorView()
        case .plan:
            PlanView()
        case .concurrency:
            ConcurrencyView()
        case .schema:
            SchemaView()
        }
    }
}

struct InspectorView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .overview:
            EmptyView()
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) { ChapterInspector(chapter: chapter).id("\(app.language.rawValue):\(id)") }
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) { ExerciseInspector(session: app.session(for: ex)).id("\(app.language.rawValue):\(id)") }
        case .editor:
            QueryEditorInspector()
        case .plan:
            PlanInspector()
        case .concurrency:
            ConcurrencyInspector()
        case .schema:
            SchemaInspector()
        }
    }
}
