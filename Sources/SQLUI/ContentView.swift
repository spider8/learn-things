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
                // Com a barra lateral fechada, os botões da janela e o dela ocupam o começo da barra.
                .onGeometryChange(for: CGFloat.self) { $0.size.width - max(0, 130 - $0.frame(in: .global).minX) } action: { detailWidth = $0 }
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
            if case .exercise(let id) = nav.route, let exercise = app.book.exercise(id: id) {
                let session = app.session(for: exercise)
                let prev = session.previousExercise, next = session.nextExercise
                ToolbarItemGroup(placement: .navigation) {
                    Button { if let prev { nav.go(.exercise(prev.id)) } } label: {
                        Label(lang.t("Previous Exercise", "Exercício anterior"), systemImage: "chevron.up")
                    }
                    .disabled(prev == nil)
                    .help(prev.map { lang.t("Previous exercise: ", "Exercício anterior: ") + "\($0.title) (⌘[)" }
                          ?? lang.t("This is the first exercise", "Este é o primeiro exercício"))
                    // A barra guarda o rótulo e a dica do botão até o `id` mudar.
                    .id("previous-\(nav.route.key)-\(lang.rawValue)")
                    Button { if let next { nav.go(.exercise(next.id)) } } label: {
                        Label(lang.t("Next Exercise", "Próximo exercício"), systemImage: "chevron.down")
                    }
                    .disabled(next == nil)
                    .help(next.map { lang.t("Next exercise: ", "Próximo exercício: ") + "\($0.title) (⌘])" }
                          ?? lang.t("This is the last exercise", "Este é o último exercício"))
                    .id("next-\(nav.route.key)-\(lang.rawValue)")
                }
            }
            if !overview {
                ToolbarItem(placement: .navigation) {
                    PathBar(section: app.sectionParts(of: nav.route).last, title: app.title(of: nav.route), counter: position,
                            limit: breadcrumbLimit, key: nav.route.key)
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
            ) + lang.resetInAppPages)
        }
        .confirmationDialog(lang.t("Reset the loja database?", "Restaurar o banco loja?"), isPresented: Bindable(app).confirmingStoreReset) {
            Button(lang.t("Reset", "Restaurar"), role: .destructive) { Task { await app.resetStore() } }
        } message: {
            Text(lang.t(
                "Everything committed to the loja database will be discarded and restored to its original state. Your progress in the guide stays intact.",
                "Tudo o que foi gravado com COMMIT no banco loja é descartado e ele volta ao estado original. Seu progresso no guia continua."
            ))
        }
    }

    private var position: String? {
        app.catalog.position(of: nav.route).map { app.language.t("\($0.index) of \($0.count)", "\($0.index) de \($0.count)") }
    }

    /// Teto de largura do caminho. O que não cabe na barra vai inteiro para o
    /// menu de sobra (»), então o caminho deixa lugar para os botões à volta dele: voltar, avançar
    /// e o marcador (140 pt), os do painel fechado e os do exercício, com as setas.
    private var breadcrumbLimit: CGFloat {
        let width = detailWidth > 0 ? detailWidth : 560
        let raw: CGFloat = if case .exercise = nav.route {
            max(120, width - (showInspector ? 440 : 480))
        } else {
            max(160, width - (showInspector ? 160 : 240))
        }
        return min(raw, 600)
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

/// O andamento e o fim de uma restauração do banco loja, na mesma faixa.
private struct StoreResetNotice: View {
    @Environment(CourseModel.self) private var app
    let reset: CourseModel.StoreReset

    var body: some View {
        let lang = app.language
        VStack(spacing: 0) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 10) {
                switch reset {
                case .running:
                    ProgressView().controlSize(.small)
                    Text(lang.t("Resetting the loja database…", "Restaurando o banco loja…"))
                case .done:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
                    Text(lang.t("The loja database is back to its original state.", "O banco loja voltou ao estado original."))
                case .failed(let message):
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                    Text(lang.t("Could not reset the loja database: \(message)", "Não foi possível restaurar o banco loja: \(message)"))
                        .textSelection(.enabled)
                }
                Spacer(minLength: 0)
                if case .failed = reset {
                    Button(lang.t("Close", "Fechar")) { app.dismissStoreReset() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
            .font(.callout)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(.bar)
        }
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
            if let reset = app.storeReset { StoreResetNotice(reset: reset) }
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
            let tint = db.failureCommand != nil ? Theme.warn : Theme.fail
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
                    Button(lang.t("Try Again", "Tentar de novo")) { Task { await db.start() } }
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
        if app.db.failureCommand != nil { return lang.t("PostgreSQL isn't installed", "O PostgreSQL não está instalado") }
        return lang.t("PostgreSQL failed to start", "O PostgreSQL não subiu")
    }
}

struct DetailView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    let route: Route

    var body: some View {
        switch route {
        case .overview:
            OverviewView()
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) {
                ChapterView(chapter: chapter, language: app.language, places: app.study.readingPlaces, anchor: nav.anchor).id("\(app.language.rawValue):\(id)")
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
