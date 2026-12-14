import LearnCore
import LearnUI
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true

    var body: some View {
        // A Visão geral ocupa a janela toda, como no app de referência: sem painel de leitura
        // e sem barra de navegação sobre a imagem. A preferência do painel não muda por isso.
        let overview = nav.route == .overview
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                // A Visão geral tem três cartões e a lista de recentes em 660 pt fixos.
                .frame(minWidth: overview ? 720 : 560, maxWidth: .infinity, maxHeight: .infinity)
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total, com a
        // sua parte da barra de ferramentas por cima, como no app de referência.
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
                        ToolbarItem(placement: .primaryAction) { inspectorToggle }
                    }
                }
        }
        .toolbar {
            if !overview {
                ToolbarItemGroup(placement: .navigation) {
                    Button { nav.goBack() } label: { Label(app.t("Back", "Voltar"), systemImage: "chevron.left") }
                        .disabled(!nav.canGoBack)
                        .help(app.t("Back (⌘[)", "Voltar (⌘[)"))
                    Button { nav.goForward() } label: { Label(app.t("Forward", "Avançar"), systemImage: "chevron.right") }
                        .disabled(!nav.canGoForward)
                        .help(app.t("Forward (⌘])", "Avançar (⌘])"))
                }
                ToolbarItem(placement: .navigation) {
                    Breadcrumb(route: nav.route)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
            Button(app.t("Reset", "Zerar"), role: .destructive) {
                nav.go(.overview)
                app.resetProgress()
            }
        } message: {
            Text(app.t(
                "Clears your progress in English: the code you wrote in exercises, passed tests, revealed hints, read chapters, recent screens, and your edited calc.gram. Progress in Portuguese stays. This cannot be undone.",
                "Apaga o progresso em português: o código que você escreveu nos exercícios, os testes passados, as dicas vistas, os capítulos lidos, as telas recentes e o calc.gram editado. O progresso em inglês fica. Não dá para desfazer."
            ))
        }
        // Sem `.toolbarBackgroundVisibility(.hidden)`: ele também desliga o efeito de borda da
        // rolagem, e o texto passava nítido por baixo do caminho na barra. O painel segue de
        // altura total só por estar no split view.
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(
                showInspector
                    ? app.t("Hide reading panel", "Esconder o painel de leitura")
                    : app.t("Show reading panel", "Mostrar o painel de leitura"),
                systemImage: "book.pages"
            )
                .symbolVariant(showInspector ? .fill : .none)
                .foregroundStyle(showInspector ? Color.accentColor : .primary)
        }
        .labelStyle(.iconOnly)
        .help(showInspector
            ? app.t("Hide reading panel (⌥⌘0)", "Esconder o painel de leitura (⌥⌘0)")
            : app.t("Show reading panel (⌥⌘0)", "Mostrar o painel de leitura (⌥⌘0)")
        )
    }
}

private struct Breadcrumb: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        HStack(spacing: 6) {
            if let parent {
                Text(parent).foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            }
            Text(title).fontWeight(.semibold)
            if let position {
                Text(position).foregroundStyle(Theme.secondary).monospacedDigit()
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.horizontal, 6)
    }

    /// "7 of 15": where the page sits in the chapter or exercise track.
    private var position: String? {
        switch route {
        case .chapter:
            let chapters = Catalog.chapters(for: app.language)
            return chapters.firstIndex { $0.route == route }.map {
                app.t("\($0 + 1) of \(chapters.count)", "\($0 + 1) de \(chapters.count)")
            }
        case .exercise(let id):
            let all = app.book.exercises
            return all.firstIndex { $0.id == id }.map {
                app.t("\($0 + 1) of \(all.count)", "\($0 + 1) de \(all.count)")
            }
        default:
            return nil
        }
    }

    private var parent: String? { app.section(of: route) }
    private var title: String { app.title(of: route) }
}

struct DetailView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) {
                ExerciseView(session: app.session(for: ex)).id("\(id)-\(app.language.rawValue)")
            }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) {
                ChapterView(chapter: chapter).id("\(id)-\(app.language.rawValue)")
            }
        case .bench:
            BenchView()
        case .library:
            LibraryView()
        case .grammar:
            GrammarView()
        case .overview:
            OverviewView()
        }
    }
}

struct InspectorView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) { ExerciseInspector(session: app.session(for: ex)).id("\(id)-\(app.language.rawValue)") }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) { ChapterInspector(chapter: chapter).id("\(id)-\(app.language.rawValue)") }
        case .bench:
            BenchInspector()
        case .library:
            LibraryInspector()
        case .grammar:
            GrammarInspector()
        case .overview:
            // A Visão geral não abre o painel (veja o `.inspector` acima).
            EmptyView()
        }
    }
}
