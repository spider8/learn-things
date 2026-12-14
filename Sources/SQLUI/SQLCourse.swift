import AppKit
import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O curso de SQL dentro do Learn Things.
public enum SQLCourse {
    public static let entry = CourseEntry(id: .sql, open: { language, route in
        UnavailableCourseHost.open(.sql, language: language) { try SQLHost(language: language, route: route) }
    }, summary: summary(_:))

    /// Exercícios resolvidos. O próximo é o primeiro ainda não resolvido.
    @MainActor static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        guard let book = try? ExerciseBook.load(from: ResourceLocator.content(language)) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let progress = ProgressStore()
        let solved = book.exercises.filter { progress.progress($0.id).solved }
        let next = book.exercises.first { !progress.progress($0.id).solved }
        return CourseSummary(done: solved.count, total: book.exercises.count, unit: unit, next: next?.title)
    }
}

@MainActor
final class SQLHost: CourseHost {
    let course = CourseID.sql
    let app: AppModel
    let navigator: Navigator

    init(language: AppLanguage, route: String?) throws {
        app = try AppModel(language: language)
        let requested = route.flatMap(Route.init(key:))
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        // Uma rota para um capítulo ou exercício que não existe mais abriria uma tela em branco.
        navigator = Navigator(start: [requested, saved].compactMap { $0 }.first(where: app.has) ?? .welcome, goReplacesAnchor: true)
        // `-anchor c01-3` (seção) ou `-anchor c01-e3` (exemplo, exercício, pergunta) rola o capítulo
        // aberto por `-route` até lá.
        navigator.anchor = UserDefaults.standard.string(forKey: "anchor")
    }

    func makeRoot() -> AnyView { AnyView(SQLRoot(app: app, navigator: navigator)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    var scalesText: Bool { false }
    func requestReset() { app.confirmingProgressReset = true }

    func helpItems() -> [HelpItem] {
        [HelpItem(app.language.t("Course Overview", "Visão geral do curso")) { [navigator] in navigator.go(.welcome) }]
            + app.catalog.tools.items.map { item in HelpItem(item.title) { [navigator] in navigator.go(item.route) } }
    }

    /// O laboratório de concorrência desfaz o que as sessões A e B mudaram em loja, e o servidor
    /// para.
    func prepareToQuit() async {
        app.progress.flush()
        await app.concurrencyLab.finish()
        await app.db.shutdown()
    }
}

/// O curso com o que as telas dele leem do ambiente, o servidor ligado ao abrir, e os menus
/// Navegar e Banco enquanto ele está aberto.
private struct SQLRoot: View {
    let app: AppModel
    let navigator: Navigator

    var body: some View {
        let lang = app.language
        ContentView()
            .environment(navigator)
            .environment(app)
            .environment(\.appLanguage, lang)
            // Barra lateral (260) + conteúdo (560) + painel (340). Com 1100 a conta não fechava e
            // a barra lateral ficava com 30 pt para fora da janela.
            .frame(minWidth: 1160)
            .task {
                await app.db.start()
                await app.runLaunchTest(on: navigator.route)
            }
            .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
            .focusedSceneValue(\.courseMenus, [navigateMenu(lang), databaseMenu(lang)])
    }

    private func navigateMenu(_ lang: AppLanguage) -> MenuContent {
        var items: [MenuContent.Item] = [
            .init(lang.t("Back", "Voltar"), shortcut: .previous, enabled: navigator.canGoBack) { navigator.goBack() },
            .init(lang.t("Forward", "Avançar"), shortcut: .next, enabled: navigator.canGoForward) { navigator.goForward() },
            .init(lang.t("Previous", "Anterior"), shortcut: KeyboardShortcut(.leftArrow, modifiers: [.command, .option]),
                  enabled: neighbor(-1) != nil, startsGroup: true) { step(-1) },
            .init(lang.t("Next", "Próximo"), shortcut: KeyboardShortcut(.rightArrow, modifiers: [.command, .option]),
                  enabled: neighbor(1) != nil) { step(1) },
            .init(lang.t("Overview", "Visão geral"), startsGroup: true) { navigator.go(.welcome) },
        ]
        items += app.catalog.tools.items.map { item in .init(item.title) { navigator.go(item.route) } }
        if case .chapter(let id) = navigator.route {
            let read = app.progress.state.visitedChapters.contains(id)
            items.append(.init(read
                               ? lang.t("Mark Chapter as Unread", "Marcar o capítulo como não lido")
                               : lang.t("Mark Chapter as Read", "Marcar o capítulo como lido"),
                               shortcut: KeyboardShortcut("l", modifiers: [.command, .shift]), startsGroup: true) {
                app.progress.setRead(id, !read)
            })
        }
        return MenuContent(title: lang.t("Navigate", "Navegar"), items: items)
    }

    private func databaseMenu(_ lang: AppLanguage) -> MenuContent {
        var items: [MenuContent.Item] = [
            .init(lang.t("Reset the loja Database…", "Restaurar o banco loja…"), enabled: app.db.isReady) { app.confirmingStoreReset = true },
            .init(lang.t("Cancel Running Query", "Interromper a consulta"), shortcut: KeyboardShortcut(".", modifiers: .command),
                  enabled: app.db.busy > 0) { app.db.cancelRunning() },
        ]
        if case .failed = app.db.status {
            items.append(.init(lang.t("Retry Startup", "Tentar iniciar de novo"), startsGroup: true) { Task { await app.db.start() } })
        }
        return MenuContent(title: lang.t("Database", "Banco"), items: items)
    }

    /// ⌥⌘← e ⌥⌘→: capítulo a capítulo no guia, exercício a exercício no playground.
    private func step(_ delta: Int) {
        if let next = neighbor(delta) { navigator.go(next) }
    }

    private func neighbor(_ delta: Int) -> Route? {
        let exercises = app.book.exercises.map { Route.exercise($0.id) }
        let sequence = exercises.contains(navigator.route) ? exercises : app.catalog.sequence
        guard let i = sequence.firstIndex(of: navigator.route), sequence.indices.contains(i + delta) else { return nil }
        return sequence[i + delta]
    }
}
