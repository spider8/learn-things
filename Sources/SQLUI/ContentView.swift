import LearnCore
import LearnUI
import SQLCore
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    let part: CoursePart

    var body: some View {
        let lang = app.language
        switch part {
        case .sidebar: Sidebar()
        case .screen:
            DetailView(route: nav.route)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Without the database banner: a screen that fits itself to the height doesn't
                // count on its space.
                .measuresPane()
                .safeAreaInset(edge: .bottom, spacing: 0) { DatabaseBanner() }
                .confirmationDialog(lang.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingProgressReset) {
                    Button(lang.t("Reset", "Zerar"), role: .destructive) {
                        nav.go(.overview)
                        app.resetProgress()
                    }
                } message: {
                    Text(lang.t(
                        "This deletes your SQL progress in both Portuguese and English: the code you wrote in exercises and examples, passed tests, viewed hints, quiz answers, read chapters, recent screens, and editor text. The store database stays intact. This cannot be undone.",
                        "Isso apaga o progresso de SQL em português e inglês: o código que você escreveu nos exercícios e exemplos, os testes passados, as dicas vistas, as respostas das perguntas, os capítulos lidos, as telas recentes e o texto do editor. O banco store permanece intacto. Não dá para desfazer."
                    ) + lang.resetInAppPages)
                }
                .confirmationDialog(lang.t("Reset the store database?", "Restaurar o banco store?"), isPresented: Bindable(app).confirmingStoreReset) {
                    Button(lang.t("Reset", "Restaurar"), role: .destructive) { Task { await app.resetStore() } }
                } message: {
                    Text(app.db.hasFailed
                         ? lang.t(
                            "The course's PostgreSQL doesn't open. If the app can't repair it, it deletes the course's own data folder (\(app.db.dataFolder)) and creates the server again, which takes about a minute. Everything committed to the store database is lost, and so is everything your scripts created in this server. Your progress in the guide stays intact, and any other PostgreSQL on this Mac is left alone.",
                            "O PostgreSQL do curso não abre. Se o app não conseguir consertá-lo, apaga a pasta de dados do próprio curso (\(app.db.dataFolder)) e cria o servidor de novo, o que leva cerca de um minuto. Perde-se tudo o que foi gravado com COMMIT no banco store e tudo o que seus scripts criaram nesse servidor. Seu progresso no guia continua, e nenhum outro PostgreSQL deste Mac é tocado.")
                         : lang.t(
                            "Everything committed to the store database will be discarded and restored to its original state. So will what your scripts changed in the course's server: roles, parameters, other databases, tablespaces, and replication slots. Your progress in the guide stays intact.",
                            "Tudo o que foi gravado com COMMIT no banco store é descartado e ele volta ao estado original. O mesmo vale para o que seus scripts mudaram no servidor do curso: papéis, parâmetros, outros bancos, tablespaces e slots de replicação. Seu progresso no guia continua."))
                }
        case .inspector: InspectorView(route: nav.route)
        case .path(let width):
            PathBar(section: app.sectionParts(of: nav.route).last ?? CourseID.sql.title(lang), title: app.title(of: nav.route), counter: position,
                    width: width, beside: buttons, key: nav.route.key)
        }
    }

    private var position: String? {
        app.catalog.position(of: nav.route).map { app.language.t("\($0.index) of \($0.count)", "\($0.index) de \($0.count)") }
    }

    private var buttons: [ScreenButton] {
        switch nav.route {
        case .exercise: [.icons(2), .named(app.language.t("Run Tests", "Testar"))]
        case .chapter: [.icons(1)]
        default: []
        }
    }
}

/// The progress and the end of a store database restore, in the same banner.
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
                    Text(lang.t("Resetting the store database…", "Restaurando o banco store…"))
                case .done:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
                    Text(lang.t("The store database is back to its original state.", "O banco store voltou ao estado original."))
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

/// What the app had to undo so the course could open. Stays until closed: it may have cost what the
/// learner saved.
private struct RescueNotice: View {
    @Environment(CourseModel.self) private var app
    let rescue: StoreDatabase.Rescue

    var body: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 10) {
                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(Theme.warn).accessibilityHidden(true)
                Text(text).textSelection(.enabled).lineLimit(8)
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
            lang.t("A parameter your scripts had saved kept PostgreSQL from opening, or asked for more memory than this Mac can spare, so the app undid the saved parameters. What you committed to the store database is still there.",
                   "Um parâmetro que seus scripts gravaram impedia o PostgreSQL de abrir, ou pedia mais memória do que este Mac pode ceder, e o app desfez os parâmetros gravados. O que você gravou no banco store continua lá.")
        case .loginTrigger:
            lang.t("An event trigger ON login kept everyone out of the store database, so the app disabled it. What you committed is still there.",
                   "Um event trigger ON login não deixava ninguém entrar no banco store, e o app o desligou. O que você gravou continua lá.")
        case .store:
            lang.t("The store database no longer opened, so the app put it back to its original state. What had been committed to it is lost.",
                   "O banco store não abria mais, e o app o voltou ao estado original. O que tinha sido gravado nele se perdeu.")
        }
    }
}

/// Banner docked at the bottom while the database starts for the first time or when it fails,
/// reserving space without covering buttons or content text.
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
            // Needing to install or reopen is a step to take, in orange; the rest is a real error.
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
                        Button(lang.t("Reset the store Database…", "Restaurar o banco store…")) { app.confirmingStoreReset = true }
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
