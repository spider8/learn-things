import DatabaseCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// O curso de banco de dados dentro do Learn Things.
public enum DatabaseCourse {
    public static let entry = CourseEntry(id: .database, open: { language, route, launch, study in
        UnavailableCourseHost.open(.database, language: language) { try DatabaseHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { StudySeed.read(.database, under: "checkpoints") }, items: items(_:),
       search: { DatabaseSearch.documents(from: DatabaseSources.resourceDirectory, language: $0) }, places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let resources = DatabaseSources.resourceDirectory
        let parts = DatabasePart.allCases.flatMap { part in
            let name = part.title(language)
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.reading($0.id).key, title: $0.title, place: name, sections: CourseSection.markdown($0.text))
            }
            let checkpoints = ((try? CheckpointBook.items(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.checkpoint($0.id).key, title: $0.title, place: name)
            }
            return readings + checkpoints
        }
        let lab = language.t("Lab", "Laboratório")
        return [CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral"))] + parts + [
            CoursePlace(route: Route.pocket.key, title: language.t("Pocket Database", "Banco de bolso"), place: lab),
            CoursePlace(route: Route.crash.key, title: language.t("Power Failure", "Queda de energia"), place: lab),
            CoursePlace(route: Route.processes.key, title: language.t("Two Processes", "Dois processos"), place: lab),
            CoursePlace(route: Route.challenges.key, title: language.t("Challenges", "Desafios"), place: lab),
        ]
    }

    /// Os checkpoints não voltam na revisão: cada um leva horas.
    static func items(_ language: AppLanguage) -> [StudyItem] {
        allItems(language).map { StudyItem(id: $0.id, title: $0.title, review: .never) }
    }

    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let all = allItems(language)
        guard !all.isEmpty else { return CourseSummary(done: 0, total: 0, unit: unit) }
        let tally = ProgressTally(items: all.map(\.id), progressFile: PieceProgressStore.defaultURL(for: .database, language: language), under: "checkpoints")
        return CourseSummary(tally, unit: unit, next: all.first { $0.id == tally.next }?.title)
    }

    private static func allItems(_ language: AppLanguage) -> [CourseItem] {
        DatabasePart.allCases.flatMap { (try? CheckpointBook.items(from: DatabaseSources.resourceDirectory, part: $0, language: language)) ?? [] }
    }
}

@MainActor
final class DatabaseHost: CourseHost {
    let course = CourseID.database
    let app: CourseModel

    init(language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        // Uma conferência (`-test`, `-scenario`) começa do banco vazio e não toca no do aluno.
        let storage = launch.test == nil && launch.scenario == nil
            ? LearnResources.supportDirectory(for: .database).appendingPathComponent("pocket-database.plist") : nil
        app = try CourseModel(language: language, route: route, launch: launch, study: study, labStorage: storage)
    }

    func makeRoot() -> AnyView { AnyView(DatabaseRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.checkpoint(id: item) != nil else { return }
        app.route = .checkpoint(item)
    }

    var location: String? { app.route.key }

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .checkpoint(let id)? where app.checkpoint(id: id) != nil:
            app.route = .checkpoint(id)
        case .reading(let id)? where app.reading(id: id) != nil:
            app.route = .reading(id)
            app.readingJump = anchor
        case .checkpoint?, .reading?, nil:
            break
        case let next?:
            app.route = next
        }
    }

    func review(item: String, run: ReviewRun) {}

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Overview & Piece Map", "Visão geral e mapa das peças")) { [app] in app.route = .overview },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.allReadings.first?.title ?? "")) { [app] in
                if let first = app.allReadings.first { app.route = .reading(first.id) }
            },
            HelpItem(app.t("Pocket Database", "Banco de bolso")) { [app] in app.route = .pocket },
            HelpItem(app.t("Power Failure", "Queda de energia")) { [app] in app.route = .crash },
            HelpItem(app.t("Two Processes", "Dois processos")) { [app] in app.route = .processes },
            HelpItem(app.t("Challenges", "Desafios")) { [app] in app.route = .challenges },
            HelpItem(app.t("SQLite: Database File Format", "SQLite: o formato do arquivo"), url: "https://www.sqlite.org/fileformat2.html", startsGroup: true),
            HelpItem(app.t("SQLite: Datatypes", "SQLite: tipos de dados"), url: "https://www.sqlite.org/datatype3.html"),
            HelpItem("SQLite: STRICT Tables", url: "https://www.sqlite.org/stricttables.html"),
            HelpItem(app.t("SQLite: Write-Ahead Logging", "SQLite: o WAL"), url: "https://www.sqlite.org/wal.html"),
            HelpItem(app.t("SQLite: The WAL-Index Format", "SQLite: o formato do -shm"), url: "https://www.sqlite.org/walformat.html"),
            HelpItem(app.t("SQLite: The Query Planner", "SQLite: o planner"), url: "https://www.sqlite.org/queryplanner.html"),
            HelpItem("CMU 15-445: Database Systems", url: "https://15445.courses.cs.cmu.edu/"),
        ]
    }
}

/// O curso com o que as telas leem do ambiente.
private struct DatabaseRoot: View {
    let app: CourseModel

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.courseFigures, DatabaseFigures.all)
            .environment(app.lab)
            .environment(app.crash)
            .environment(app.processes)
            .environment(app.challenges)
    }
}

struct ContentView: View {
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 900

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
                .measuresBreadcrumb($detailWidth)
        }
        .inspector(isPresented: $showInspector) {
            inspector
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { InspectorToggle(isPresented: $showInspector, language: app.language) }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .toolbar {
            if let nav = stepNavigation {
                ToolbarItemGroup(placement: .navigation) {
                    Button(action: nav.goPrevious) {
                        Label(nav.previousLabel, systemImage: "chevron.up")
                    }
                    .disabled(nav.previousTitle == nil)
                    .help(nav.previousHelp)
                    .accessibilityLabel(nav.previousLabel)
                    // The toolbar keeps a button's label and help until its id changes.
                    .id("previous-\(nav.previousHelp)")

                    Button(action: nav.goNext) {
                        Label(nav.nextLabel, systemImage: "chevron.down")
                    }
                    .disabled(nav.nextTitle == nil)
                    .help(nav.nextHelp)
                    .accessibilityLabel(nav.nextLabel)
                    .id("next-\(nav.nextHelp)")
                }
            }
            ToolbarItem(placement: .navigation) { breadcrumb }
                .sharedBackgroundVisibility(.hidden)
        }
        .focusedSceneValue(\.hasInspector, true)
        .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
            Button(app.t("Reset", "Zerar"), role: .destructive) { app.resetProgress() }
            Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(app.t(
                "Deletes the code you wrote in the checkpoints in English and, in both languages, passed tests, revealed hints and read chapters. The code you wrote in Portuguese stays. This cannot be undone.",
                "Apaga o código que você escreveu nos checkpoints em português e, nos dois idiomas, os testes passados, as dicas vistas e os capítulos lidos. O código que você escreveu em inglês fica. Não dá para desfazer."
            ) + app.language.resetInAppPages)
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .pocket: PocketView()
        case .crash: CrashView()
        case .processes: ProcessesView()
        case .challenges: ChallengesView()
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointView(session: app.session(checkpoint))
                    .id("\(checkpoint.id)-\(app.language.rawValue)")
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingView(reading: reading, course: app).id("\(reading.id)-\(app.language.rawValue)")
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .overview: OverviewInspector()
        case .pocket: PocketInspector()
        case .crash: CrashInspector()
        case .processes: ProcessesInspector()
        case .challenges: ChallengesInspector()
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointInspector(session: app.session(checkpoint))
                    .id("\(checkpoint.id)-\(app.language.rawValue)")
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingInspector(reading: reading, course: app).id("\(reading.id)-\(app.language.rawValue)")
            }
        }
    }

    private struct StepNav {
        let previousLabel: String
        let nextLabel: String
        let previousTitle: String?
        let nextTitle: String?
        let previousHelp: String
        let nextHelp: String
        let goPrevious: () -> Void
        let goNext: () -> Void
    }

    private var stepNavigation: StepNav? {
        switch app.route {
        case .checkpoint:
            guard let cp = app.currentCheckpoint else { return nil }
            let prev = app.checkpoint(before: cp)
            let next = app.checkpoint(after: cp)
            return StepNav(
                previousLabel: app.t("Previous checkpoint", "Checkpoint anterior"),
                nextLabel: app.t("Next checkpoint", "Próximo checkpoint"),
                previousTitle: prev?.title,
                nextTitle: next?.title,
                previousHelp: prev.map {
                    app.t("Previous checkpoint: \($0.title) (⌘[)", "Checkpoint anterior: \($0.title) (⌘[)")
                } ?? app.t("This is the first checkpoint", "Este é o primeiro checkpoint"),
                nextHelp: next.map {
                    app.t("Next checkpoint: \($0.title) (⌘])", "Próximo checkpoint: \($0.title) (⌘])")
                } ?? app.t("This is the last checkpoint", "Este é o último checkpoint"),
                goPrevious: { if let prev { app.route = .checkpoint(prev.id) } },
                goNext: { if let next { app.route = .checkpoint(next.id) } }
            )
        case .reading:
            guard let reading = app.currentReading else { return nil }
            let prev = app.reading(before: reading)
            let next = app.reading(after: reading)
            return StepNav(
                previousLabel: app.t("Previous chapter", "Capítulo anterior"),
                nextLabel: app.t("Next chapter", "Próximo capítulo"),
                previousTitle: prev?.title,
                nextTitle: next?.title,
                previousHelp: prev.map {
                    app.t("Previous chapter: \($0.title)", "Capítulo anterior: \($0.title)")
                } ?? app.t("This is the first chapter", "Este é o primeiro capítulo"),
                nextHelp: next.map {
                    app.t("Next chapter: \($0.title)", "Próximo capítulo: \($0.title)")
                } ?? app.t("This is the last chapter", "Este é o último capítulo"),
                goPrevious: { if let prev { app.route = .reading(prev.id) } },
                goNext: { if let next { app.route = .reading(next.id) } }
            )
        default:
            return nil
        }
    }

    private var readingCounter: String? {
        guard let reading = app.currentReading else { return nil }
        let chapters = app.chapters(with: reading)
        let idx = (chapters.firstIndex(of: reading) ?? 0) + 1
        return app.t("\(idx) of \(chapters.count)", "\(idx) de \(chapters.count)")
    }

    private var partName: String {
        (app.currentPart ?? .file).title(app.language)
    }

    private var breadcrumb: some View {
        let (section, title, counter): (String, String, String?) = switch app.route {
        case .overview: (app.t("Database", "Banco de dados"), app.t("Overview", "Visão geral"), nil)
        case .pocket: (app.t("Lab", "Laboratório"), app.t("Pocket Database", "Banco de bolso"), nil)
        case .crash: (app.t("Lab", "Laboratório"), app.t("Power Failure", "Queda de energia"), nil)
        case .processes: (app.t("Lab", "Laboratório"), app.t("Two Processes", "Dois processos"), nil)
        case .challenges: (app.t("Lab", "Laboratório"), app.t("Challenges", "Desafios"), nil)
        case .checkpoint:
            (partName, app.currentCheckpoint.map { "\($0.number) · \($0.title)" } ?? "", nil)
        case .reading:
            (partName, app.currentReading?.title ?? "", readingCounter)
        }
        let screen: CourseBreadcrumb.Screen = switch app.route {
        case .checkpoint: .checkpoint
        case .reading: .reading
        default: .other
        }
        return CourseBreadcrumb(section: section, title: title, counter: counter, screen: screen, width: detailWidth, key: app.route.key)
    }
}

struct Sidebar: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            list
                .safeAreaBar(edge: .top, spacing: 4) {
                    VStack(spacing: 2) {
                        CourseSwitcher(.database)
                        FileHeader()
                    }
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
            Divider().padding(.horizontal, 12)
            progress
        }
        .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
    }

    private var progress: some View {
        let all = app.allCheckpoints
        let solved = all.filter { app.progress.progress($0.id).solved }.count
        return SidebarProgress(
            value: Double(solved), total: Double(max(all.count, 1)),
            summary: app.t("\(solved) of \(all.count) pieces", "\(solved) de \(all.count) peças")
        )
    }

    private var list: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
                NavigationLink(value: Route.overview) {
                    SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
                }
                .id(Route.overview)
                ForEach(Array(app.contents.enumerated()), id: \.element.part) { index, content in
                    Section(app.t("Part \(index + 1) · ", "Parte \(index + 1) · ") + content.part.title(app.language)) {
                        chapters(content.readings)
                        checkpoints(content.book.checkpoints)
                    }
                }
                Section(app.t("Lab", "Laboratório")) {
                    NavigationLink(value: Route.pocket) {
                        SidebarLabel(title: app.t("Pocket Database", "Banco de bolso"), symbol: "cylinder.split.1x2")
                    }
                    .id(Route.pocket)
                    NavigationLink(value: Route.crash) {
                        SidebarLabel(title: app.t("Power Failure", "Queda de energia"), symbol: "bolt.slash")
                    }
                    .id(Route.crash)
                    NavigationLink(value: Route.processes) {
                        SidebarLabel(title: app.t("Two Processes", "Dois processos"), symbol: "square.on.square.dashed")
                    }
                    .id(Route.processes)
                    NavigationLink(value: Route.challenges) {
                        SidebarLabel(title: app.t("Challenges", "Desafios"), symbol: "flag.checkered")
                    }
                    .id(Route.challenges)
                }
            }
            .listStyle(.sidebar)
            .sidebarAutoScroll(proxy: proxy, route: app.route)
        }
    }

    private func checkpoints(_ list: [Checkpoint]) -> some View {
        ForEach(list) { checkpoint in
            NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
            }
            .id(Route.checkpoint(checkpoint.id))
        }
    }

    private func chapters(_ list: [Reading]) -> some View {
        ForEach(list) { reading in
            NavigationLink(value: Route.reading(reading.id)) {
                Label {
                    HStack(spacing: 6) {
                        Text(reading.title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        SidebarBookmark(route: Route.reading(reading.id).key)
                        if app.progress.isRead(reading.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .rowTint(Theme.pass)
                                .accessibilityLabel(app.t("read", "lido"))
                        }
                    }
                } icon: {
                    Image(systemName: "book").whiteWhenSelected()
                }
                .whiteWhenSelected()
            }
            .id(Route.reading(reading.id))
        }
    }
}

private struct CheckpointRow: View {
    @Environment(\.appLanguage) private var lang
    let checkpoint: Checkpoint
    let progress: CheckpointProgress

    var body: some View {
        Label {
            HStack(spacing: 6) {
                Text(checkpoint.title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                SidebarBookmark(route: Route.checkpoint(checkpoint.id).key)
                if progress.solved {
                    Image(systemName: "checkmark.circle.fill").rowTint(Theme.pass).accessibilityLabel(lang.t("solved", "resolvido"))
                } else if progress.total > 0 {
                    Text("\(progress.passed)/\(progress.total)")
                        .font(.subheadline.monospacedDigit())
                        .rowTint(Theme.secondary)
                }
            }
        } icon: {
            Text("\(checkpoint.number)")
                .font(.subheadline.weight(.semibold).monospaced())
                .rowTint(progress.solved ? Theme.pass : Theme.secondary)
        }
        .whiteWhenSelected()
        .help(checkpoint.concept)
    }
}

/// Embaixo do seletor de curso: o arquivo do Banco de bolso e o tamanho dele.
private struct FileHeader: View {
    @Environment(CourseModel.self) private var app
    @Environment(PocketLab.self) private var lab

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "cylinder.split.1x2")
                .font(.body.weight(.semibold))
                .foregroundStyle(CourseID.database.accessibleColor)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.t("pocket.db", "bolso.db")).font(.body.weight(.semibold).monospaced())
                Text(size)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .help(app.t("The Pocket Database file: one page of 4,096 bytes per square on the map",
                    "O arquivo do Banco de bolso: uma página de 4.096 bytes por quadrado no mapa"))
        .accessibilityElement(children: .combine)
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
    }

    private var size: String {
        guard lab.opened else { return app.t("SQLite format 3", "formato SQLite 3") }
        let lang = app.language
        let tables = lab.overview.schema.filter { !$0.isIndex }.count
        return lang.count(lab.overview.pageCount, "page", "pages", "página", "páginas") + " · "
            + lang.count(tables, "table", "tables", "tabela", "tabelas")
    }
}
