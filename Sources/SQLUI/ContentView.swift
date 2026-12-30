import LearnCore
import LearnUI
import SQLCore
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 0

    var body: some View {
        let lang = app.language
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
        .inspector(isPresented: $showInspector) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItemGroup(placement: .primaryAction) {
                        if case .chapter(let id) = nav.route {
                            ReadToggle(isRead: app.isRead(id), language: lang) { app.setChapterRead(id, $0) }
                        }
                        InspectorToggle(isPresented: $showInspector, language: lang)
                    }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .toolbar {
            StepToolbar(CourseSteps(app.path, at: nav.route.key), language: lang) { nav.open(step: $0) }
            ToolbarItem(placement: .navigation) {
                PathBar(section: app.sectionParts(of: nav.route).last ?? CourseID.sql.title(lang), title: app.title(of: nav.route), counter: position,
                        limit: breadcrumbLimit, key: nav.route.key)
            }
            .sharedBackgroundVisibility(.hidden)
        }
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
            Text(app.db.hasFailed
                 ? lang.t(
                    "The course's PostgreSQL doesn't open. If the app can't repair it, it deletes the course's own data folder (\(app.db.dataFolder)) and creates the server again, which takes about a minute. Everything committed to the loja database is lost, and so is everything your scripts created in this server. Your progress in the guide stays intact, and any other PostgreSQL on this Mac is left alone.",
                    "O PostgreSQL do curso não abre. Se o app não conseguir consertá-lo, apaga a pasta de dados do próprio curso (\(app.db.dataFolder)) e cria o servidor de novo, o que leva cerca de um minuto. Perde-se tudo o que foi gravado com COMMIT no banco loja e tudo o que seus scripts criaram nesse servidor. Seu progresso no guia continua, e nenhum outro PostgreSQL deste Mac é tocado.")
                 : lang.t(
                    "Everything committed to the loja database will be discarded and restored to its original state. So will what your scripts changed in the course's server: roles, parameters, other databases, tablespaces, and replication slots. Your progress in the guide stays intact.",
                    "Tudo o que foi gravado com COMMIT no banco loja é descartado e ele volta ao estado original. O mesmo vale para o que seus scripts mudaram no servidor do curso: papéis, parâmetros, outros bancos, tablespaces e slots de replicação. Seu progresso no guia continua."))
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
        let raw: CGFloat = switch nav.route {
        case .exercise: max(120, width - (showInspector ? 440 : 480))
        case .chapter: max(160, width - (showInspector ? 240 : 320))
        default: max(160, width - (showInspector ? 160 : 240))
        }
        return min(raw, 600)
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
                }
                Spacer(minLength: 0)
            }
            .font(.callout)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}

/// O que o app teve de desfazer para o curso abrir. Fica até ser fechado: pode ter custado o que o aluno gravou.
private struct RescueNotice: View {
    @Environment(CourseModel.self) private var app
    let rescue: StoreDatabase.Rescue

    var body: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 10) {
                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(Theme.warn).accessibilityHidden(true)
                Text(text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button(app.language.t("Close", "Fechar")) { app.db.rescue = nil }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .font(.callout)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }

    private var text: String {
        let lang = app.language
        return switch rescue {
        case .settings:
            lang.t("A parameter your scripts had saved kept PostgreSQL from opening, or asked for more memory than this Mac can spare, so the app undid the saved parameters. What you committed to the loja database is still there.",
                   "Um parâmetro que seus scripts gravaram impedia o PostgreSQL de abrir, ou pedia mais memória do que este Mac pode ceder, e o app desfez os parâmetros gravados. O que você gravou no banco loja continua lá.")
        case .loginTrigger:
            lang.t("An event trigger ON login kept everyone out of the loja database, so the app disabled it. What you committed is still there.",
                   "Um event trigger ON login não deixava ninguém entrar no banco loja, e o app o desligou. O que você gravou continua lá.")
        case .store:
            lang.t("The loja database no longer opened, so the app put it back to its original state. What had been committed to it is lost.",
                   "O banco loja não abria mais, e o app o voltou ao estado original. O que tinha sido gravado nele se perdeu.")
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
            if let reset = app.storeReset { StoreResetNotice(reset: reset) } else if let rescue = app.db.rescue { RescueNotice(rescue: rescue) }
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
                    if db.canReset {
                        Button(lang.t("Reset the loja Database…", "Restaurar o banco loja…")) { app.confirmingStoreReset = true }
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
                ChapterView(chapter: chapter, places: app.study.readingPlaces, anchor: nav.anchor).id(id)
            }
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) {
                ExerciseView(session: app.session(for: ex)).id(id)
            }
        case .editor:
            QueryEditorView()
        case .plan:
            PlanView().figureControls(from: .regular)
        case .concurrency:
            ConcurrencyView().figureControls(from: .regular)
        case .schema:
            SchemaView().figureControls(from: .regular)
        }
    }
}

struct InspectorView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .overview:
            OverviewInspector()
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) { ChapterInspector(chapter: chapter).id(id) }
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) { ExerciseInspector(session: app.session(for: ex)).id(id) }
        case .editor:
            QueryEditorInspector()
        case .plan:
            PlanInspector().figureControls(from: .regular)
        case .concurrency:
            ConcurrencyInspector().figureControls(from: .regular)
        case .schema:
            SchemaInspector().figureControls(from: .regular)
        }
    }
}
