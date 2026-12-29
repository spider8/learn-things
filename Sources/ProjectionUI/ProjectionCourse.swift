import ProjectionCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// O curso de projeção dentro do Learn Things.
public enum ProjectionCourse {
    public static let entry = CourseEntry(id: .projection, open: { language, route, launch, study in
        UnavailableCourseHost.open(.projection, language: language) { try ProjectionHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { StudySeed.read(.projection, under: "checkpoints") }, items: items(_:),
       search: { ProjectionSearch.documents(from: ProjectionSources.resourceDirectory, language: $0) }, places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let resources = ProjectionSources.resourceDirectory
        let parts = ProjectionPart.allCases.flatMap { part in
            let name = part.title(language)
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.reading($0.id).key, title: $0.title, place: name, sections: CourseSection.markdown($0.text))
            }
            let checkpoints = ((try? CheckpointBook.items(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.checkpoint($0.id).key, title: $0.title, place: name)
            }
            return readings + checkpoints
        }
        return [
            CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral")),
            CoursePlace(route: Route.guide.key, title: language.t("Guided path", "Percurso guiado")),
        ] + parts
            + [CoursePlace(route: Route.pocket.key, title: language.t("Pocket Projector", "Projetor de bolso"))]
    }

    /// Os checkpoints não voltam na revisão: cada um leva horas.
    static func items(_ language: AppLanguage) -> [StudyItem] {
        allItems(language).map { StudyItem(id: $0.id, title: $0.title, review: .never) }
    }

    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let all = allItems(language)
        guard !all.isEmpty else { return CourseSummary(done: 0, total: 0, unit: unit) }
        let tally = ProgressTally(items: all.map(\.id), progressFile: PieceProgressStore.defaultURL(for: .projection, language: language), under: "checkpoints")
        return CourseSummary(tally, unit: unit, next: all.first { $0.id == tally.next }?.title)
    }

    private static func allItems(_ language: AppLanguage) -> [CourseItem] {
        ProjectionPart.allCases.flatMap { (try? CheckpointBook.items(from: ProjectionSources.resourceDirectory, part: $0, language: language)) ?? [] }
    }
}

@MainActor
final class ProjectionHost: CourseHost {
    let course = CourseID.projection
    let app: CourseModel

    init(language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        app = try CourseModel(language: language, route: route, launch: launch, study: study)
    }

    func makeRoot() -> AnyView { AnyView(ProjectionRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() {
        app.lab.save(to: app.progress)
        app.progress.flush()
    }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.checkpoint(id: item) != nil else { return }
        app.route = .checkpoint(item)
    }

    var location: String? { app.route.key }
    var path: [CourseStep] { app.path }
    func open(step key: String) { app.open(step: key) }
    var screenMenu: MenuContent? { app.screenMenu }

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
            HelpItem(app.t("Overview", "Visão geral")) { [app] in app.route = .overview },
            HelpItem(app.t("Guided path", "Percurso guiado")) { [app] in app.route = .guide },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.readings(.plane).first?.title ?? "")) { [app] in
                if let first = app.readings(.plane).first { app.route = .reading(first.id) }
            },
            HelpItem(app.t("Pocket Projector", "Projetor de bolso")) { [app] in app.route = .pocket },
        ]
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
            StepToolbar(CourseSteps(app.path, at: app.route.key), language: app.language) { app.open(step: $0) }
            ToolbarItem(placement: .navigation) { breadcrumb }
                .sharedBackgroundVisibility(.hidden)
        }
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
        case .guide: PocketView(guided: true).figureControls(from: .regular)
        case .pocket: PocketView(guided: false).figureControls(from: .regular)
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
        case .guide: PocketInspector(guided: true).figureControls(from: .regular)
        case .pocket: PocketInspector(guided: false).figureControls(from: .regular)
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

    private var readingCounter: String? {
        guard let reading = app.currentReading else { return nil }
        let chapters = app.chapters(with: reading)
        let idx = (chapters.firstIndex(of: reading) ?? 0) + 1
        return app.t("\(idx) of \(chapters.count)", "\(idx) de \(chapters.count)")
    }

    private var partName: String {
        app.currentPart?.title(app.language) ?? ""
    }

    private var breadcrumb: some View {
        let (section, title, counter): (String, String, String?) = switch app.route {
        case .overview: (CourseID.projection.title(app.language), app.t("Overview", "Visão geral"), nil)
        case .guide: (CourseID.projection.title(app.language), app.t("Guided path", "Percurso guiado"), nil)
        case .pocket: (app.t("Lab", "Laboratório"), app.t("Pocket Projector", "Projetor de bolso"), nil)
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
                    CourseSwitcher(.projection)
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
                NavigationLink(value: Route.guide) {
                    SidebarLabel(title: app.t("Guided path", "Percurso guiado"), symbol: "signpost.right")
                }
                .id(Route.guide)
                ForEach(ProjectionPart.allCases, id: \.self) { part in
                    SidebarGroup(app.t("Part \(part.number) · ", "Parte \(part.number) · ") + part.title(app.language)) {
                        chapters(app.readings(part))
                        checkpoints(app.book(part).checkpoints)
                    }
                }
                SidebarGroup(app.t("Lab", "Laboratório")) {
                    NavigationLink(value: Route.pocket) {
                        SidebarLabel(title: app.t("Pocket Projector", "Projetor de bolso"), symbol: "cube")
                    }
                    .id(Route.pocket)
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
                            ReadMark()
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

/// O curso com o que as telas leem do ambiente.
private struct ProjectionRoot: View {
    let app: CourseModel

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.courseFigures, ProjectionFigures.all)
            .environment(app.lab)
    }
}
