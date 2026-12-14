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
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
                .overlay(alignment: .bottom) { DatabaseBanner() }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total em
        // vidro, com a sua parte da barra de ferramentas por cima, como no app de referência.
        // Na Visão geral o painel some sem que a preferência mude: o SwiftUI devolve `false` ao
        // binding nessa hora, e gravá-lo deixava o painel fechado em todas as outras telas. A
        // rota é lida na hora: quem recebe o `false` é o binding criado antes da troca de tela.
        .inspector(isPresented: Binding(get: { showInspector && !overview }, set: { if nav.route != .overview { showInspector = $0 } })) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
                .background { BehindWindowMaterial().ignoresSafeArea() }
                .toolbar {
                    if !overview {
                        ToolbarSpacer(.flexible)
                        ToolbarItemGroup(placement: .primaryAction) {
                            if case .chapter(let id) = nav.route { ReadToggle(chapter: id) }
                            inspectorToggle
                        }
                    }
                }
        }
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
                // Um item para cada forma, e não um só que muda de texto: a barra media o item
                // quando ele entrava e cortava o caminho inteiro que chegava depois.
                if detailWidth < 720 {
                    ToolbarItem(placement: .navigation) { Breadcrumb(route: nav.route, compact: true) }
                        .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .navigation) { Breadcrumb(route: nav.route, compact: false) }
                        .sharedBackgroundVisibility(.hidden)
                }
            }
        }
        // Sem `.toolbarBackgroundVisibility(.hidden)`: ele também desliga o efeito de borda da
        // rolagem, e o texto passava nítido por baixo do caminho na barra. O painel segue de
        // altura total.
        .confirmationDialog(lang.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingProgressReset) {
            Button(lang.t("Reset", "Zerar"), role: .destructive) {
                nav.go(.overview)
                app.resetProgress()
            }
        } message: {
            Text(lang.t(
                "Clears the code you wrote in exercises and examples, passed tests, viewed hints, quiz answers, read chapters, recent screens, and editor text. The loja database is unchanged. This cannot be undone.",
                "Apaga o código que você escreveu nos exercícios e exemplos, os testes passados, as dicas vistas, as respostas das perguntas, os capítulos lidos, as telas recentes e o texto do editor. O banco loja não muda. Não dá para desfazer."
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

    private var inspectorToggle: some View {
        let lang = app.language
        return Button { showInspector.toggle() } label: {
            Label(showInspector ? lang.t("Hide Inspector", "Esconder o painel") : lang.t("Show Inspector", "Mostrar o painel"), systemImage: "book.pages")
                .symbolVariant(showInspector ? .fill : .none)
                .foregroundStyle(showInspector ? Theme.link : .primary)
        }
        .labelStyle(.iconOnly)
        .help(showInspector ? lang.t("Hide Inspector (⌥⌘0)", "Esconder o painel (⌥⌘0)") : lang.t("Show Inspector (⌥⌘0)", "Mostrar o painel (⌥⌘0)"))
    }
}

/// O ✓ ao lado do botão do painel: marca o capítulo como lido, como no app de referência.
private struct ReadToggle: View {
    @Environment(CourseModel.self) private var app
    let chapter: String

    var body: some View {
        let lang = app.language
        let read = app.progress.state.visitedChapters.contains(chapter)
        Button { app.progress.setRead(chapter, !read) } label: {
            Label(read ? lang.t("Mark as unread", "Marcar como não lido") : lang.t("Mark as read", "Marcar como lido"), systemImage: "checkmark.circle")
                .symbolVariant(read ? .fill : .none)
                .foregroundStyle(read ? Theme.pass : .primary)
        }
        .labelStyle(.iconOnly)
        .help(read ? lang.t("Read. Click to mark as unread", "Lido. Clique para marcar como não lido") : lang.t("Mark as read", "Marcar como lido"))
    }
}

/// Na largura mínima o caminho inteiro empurrava o botão Testar para o menu » da barra; ali só
/// o título da tela fica.
private struct Breadcrumb: View {
    @Environment(CourseModel.self) private var app
    let route: Route
    let compact: Bool

    var body: some View {
        let lang = app.language
        HStack(spacing: 6) {
            if !compact, let parent = app.section(of: route) {
                Text(parent).foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
            }
            Text(app.title(of: route)).fontWeight(.semibold)
            if let position = app.catalog.position(of: route) {
                Text(lang.t("\(position.index) of \(position.count)", "\(position.index) de \(position.count)"))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                    .padding(.leading, 4)
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.horizontal, 6)
    }
}

/// Aviso flutuante enquanto o banco sobe pela primeira vez, ou quando ele falhou. Fica embaixo,
/// fora do caminho do título da tela.
private struct DatabaseBanner: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let lang = app.language
        switch app.db.status {
        case .ready:
            EmptyView()
        case .starting(let step, let fraction):
            HStack(spacing: 12) {
                ProgressView(value: fraction).frame(width: 120)
                Text(step).font(.callout).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: .capsule)
            .padding(.bottom, 16)
            .accessibilityElement(children: .combine)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Label(lang.t("PostgreSQL failed to start", "O PostgreSQL não subiu"), systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.fail)
                Text(message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                Button(lang.t("Try Again", "Tentar de novo")) { Task { await app.db.start() } }.buttonStyle(.glass)
            }
            .padding(16)
            .frame(maxWidth: 560, alignment: .leading)
            .glassEffect(.regular.tint(Theme.fail.opacity(0.12)), in: .rect(cornerRadius: Theme.cardRadius))
            .padding(.bottom, 16)
        }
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
