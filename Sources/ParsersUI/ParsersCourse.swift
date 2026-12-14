import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// O curso de Parsers dentro do Learn Things.
public enum ParsersCourse {
    public static let entry = CourseEntry(id: .parsers, open: { language, route in
        UnavailableCourseHost.open(.parsers, language: language) { try ParsersHost(language: language, route: route) }
    }, summary: summary(_:))

    /// Exercícios resolvidos; o progresso da barra lateral também conta os capítulos lidos.
    @MainActor static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        guard let book = try? ExerciseBook.load(from: ResourceLocator.directory(for: language)) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let progress = ProgressStore(language: language)
        let solved = book.exercises.filter { progress.progress($0.id).solved }
        let next = book.exercises.first { !progress.progress($0.id).solved }
        return CourseSummary(done: solved.count, total: book.exercises.count, unit: unit, next: next?.title)
    }
}

@MainActor
final class ParsersHost: CourseHost {
    let course = CourseID.parsers
    let app: AppModel
    let navigator: Navigator

    init(language: AppLanguage, route: String?) throws {
        app = try AppModel(language: language)
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        navigator = Navigator(start: route.flatMap(Route.init(key:)) ?? saved ?? .welcome)
        // `-anchor demo-lr` (um diagrama) ou `-anchor conflitos` (uma seção) rola o capítulo ou a
        // biblioteca aberta por `-route` até lá.
        navigator.anchor = UserDefaults.standard.string(forKey: "anchor")
    }

    func makeRoot() -> AnyView { AnyView(ParsersRoot(app: app, navigator: navigator)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func prepareToQuit() async { app.progress.flush() }
    var scalesText: Bool { false }
    func requestReset() { app.confirmingReset = true }

    func helpItems() -> [HelpItem] {
        let firstChapter = Catalog.chapters(for: app.language)[0]
        return [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [navigator] in navigator.go(.welcome) },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + firstChapter.title) { [navigator] in navigator.go(firstChapter.route) },
            HelpItem(app.t("Glossary", "Glossário")) { [navigator] in navigator.go(.chapter("glossario")) },
        ]
    }
}

/// O curso com o que as telas dele leem do ambiente, e o menu Navegar enquanto ele está aberto.
private struct ParsersRoot: View {
    let app: AppModel
    let navigator: Navigator

    var body: some View {
        ContentView()
            .environment(navigator)
            .environment(app)
            .environment(\.locale, app.language.locale)
            .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
            .focusedSceneValue(\.courseMenus, [navigateMenu])
    }

    /// Voltar e avançar no histórico, e as quatro telas fixas do curso.
    private var navigateMenu: MenuContent {
        MenuContent(title: app.t("Navigate", "Navegar"), items: [
            .init(app.t("Back", "Voltar"), shortcut: .previous, enabled: navigator.canGoBack) { navigator.goBack() },
            .init(app.t("Forward", "Avançar"), shortcut: .next, enabled: navigator.canGoForward) { navigator.goForward() },
            .init(app.t("Overview", "Visão geral"), shortcut: KeyboardShortcut("1", modifiers: .command), startsGroup: true) { navigator.go(.welcome) },
            .init(app.t("Grammar", "Gramática"), shortcut: KeyboardShortcut("2", modifiers: .command)) { navigator.go(.grammar) },
            .init(app.t("Parsing Bench", "Bancada de parsing"), shortcut: KeyboardShortcut("3", modifiers: .command)) { navigator.go(.bench) },
            .init(app.t("Scanner Library", "Biblioteca do Scanner"), shortcut: KeyboardShortcut("4", modifiers: .command)) { navigator.go(.library) },
        ])
    }
}

extension ExerciseSession {
    /// O menu Exercício enquanto este exercício está aberto. Fora dele o ⌘↩ passa para o
    /// Analisar da bancada.
    func menu(_ app: AppModel) -> MenuContent {
        MenuContent(title: app.t("Exercise", "Exercício"), items: [
            .init(app.t("Run Tests", "Rodar os testes"), shortcut: .run) { self.runTests() },
            .init(app.t("Show a Hint", "Mostrar uma dica"), enabled: hintsShown < exercise.hints.count, startsGroup: true) { self.showNextHint() },
            .init(app.t("View Solution…", "Ver a solução…")) { self.requestSolution() },
            .init(app.t("Reset to Starter Code", "Recomeçar do código inicial"), enabled: code != exercise.starter, startsGroup: true) { self.resetToStarter() },
        ])
    }
}
