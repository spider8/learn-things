import LearnCore
import LearnUI
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 800

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total, com a
        // sua parte da barra de ferramentas por cima, como no app de referência.
        .inspector(isPresented: $showInspector) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { InspectorToggle(isPresented: $showInspector, language: app.language) }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .focusedSceneValue(\.hasInspector, true)
        .toolbar {
            StepToolbar(CourseSteps(app.path, at: nav.route.key), language: app.language) { nav.open(step: $0) }
            ToolbarItem(placement: .navigation) {
                Breadcrumb(route: nav.route, detailWidth: detailWidth)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
            Button(app.t("Reset", "Zerar"), role: .destructive) {
                nav.go(.overview)
                app.resetProgress()
            }
        } message: {
            Text(app.t(
                "Clears the code you wrote in exercises, recent screens and your edited calc.gram, in English, and, in both languages, passed tests, revealed hints and read chapters. What you wrote in Portuguese stays. This cannot be undone.",
                "Apaga o código que você escreveu nos exercícios, as telas recentes e o calc.gram editado, em português, e, nos dois idiomas, os testes passados, as dicas vistas e os capítulos lidos. O que você escreveu em inglês fica. Não dá para desfazer."
            ) + app.language.resetInAppPages)
        }
    }
}

private struct Breadcrumb: View {
    @Environment(CourseModel.self) private var app
    let route: Route
    let detailWidth: CGFloat

    /// O que os botões da tela deixam para o caminho.
    private var limit: CGFloat {
        let reserved: CGFloat = switch route {
        case .exercise: 470
        case .bench: 310
        case .chapter: 300
        default: 180
        }
        return min(460, max(110, detailWidth - reserved))
    }

    var body: some View {
        PathBar(section: app.sectionParts(of: route).last ?? CourseID.parsers.title(app.language), title: app.title(of: route), counter: position, limit: limit, key: route.key)
    }

    /// "7 of 15": where the page sits among the chapters. An exercise says it above its title.
    private var position: String? {
        switch route {
        case .chapter:
            let chapters = Catalog.chapters(for: app.language)
            return chapters.firstIndex { $0.route == route }.map {
                app.t("\($0 + 1) of \(chapters.count)", "\($0 + 1) de \(chapters.count)")
            }
        default:
            return nil
        }
    }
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
                ChapterView(chapter: chapter, language: app.language).id("\(id)-\(app.language.rawValue)")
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
            OverviewInspector()
        }
    }
}
