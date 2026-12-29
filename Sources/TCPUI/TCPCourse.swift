import LearnCore
import LearnUI
import SwiftUI
import PieceCore
import PieceUI
import TCPCore

/// The TCP course inside Learn Things.
public enum TCPCourse {
    public static let entry = CourseEntry(id: .tcp, open: { language, route, launch, study in
        UnavailableCourseHost.open(.tcp, language: language) { try TCPHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { StudySeed.read(.tcp, under: "checkpoints") }, items: items(_:),
       search: { TCPSearch.documents(from: StackSources.resourceDirectory, language: $0) }, places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let resources = StackSources.resourceDirectory
        let parts = Part.allCases.flatMap { part in
            let name = part == .http ? "HTTP" : "TCP"
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.reading($0.id).key, title: $0.title, place: name, sections: CourseSection.markdown($0.text))
            }
            let checkpoints = ((try? CheckpointBook.items(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.checkpoint($0.id).key, title: $0.title, place: name)
            }
            return readings + checkpoints
        }
        let tools = [
            CoursePlace(route: Route.network.key, title: language.t("Pocket Network", "Rede de bolso")),
            CoursePlace(route: Route.sender.key, title: language.t("Sender & Retransmission", "Emissor e retransmissão")),
            CoursePlace(route: Route.challenges.key, title: language.t("Challenges", "Desafios")),
            CoursePlace(route: Route.httpClient.key, title: language.t("HTTP Client", "Cliente HTTP")),
        ]
        return [CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral"))] + parts + tools
    }

    /// Os checkpoints não voltam na revisão: cada um leva horas.
    static func items(_ language: AppLanguage) -> [StudyItem] {
        let resources = StackSources.resourceDirectory
        let tcp = (try? CheckpointBook.items(from: resources, language: language)) ?? []
        let http = (try? CheckpointBook.items(from: resources, part: .http, language: language)) ?? []
        let beyond = (try? CheckpointBook.items(from: resources, part: .beyond, language: language)) ?? []
        return (tcp + http + beyond).map { StudyItem(id: $0.id, title: $0.title, review: .never) }
    }

    /// Pieces built: the checkpoints of TCP and HTTP. The optional ones do not count toward the course.
    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let resources = StackSources.resourceDirectory
        guard let tcp = try? CheckpointBook.items(from: resources, language: language),
              let http = try? CheckpointBook.items(from: resources, part: .http, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let all = tcp + http
        let tally = ProgressTally(items: all.map(\.id), progressFile: PieceProgressStore.defaultURL(for: .tcp, language: language), under: "checkpoints")
        return CourseSummary(tally, unit: unit, next: all.first { $0.id == tally.next }?.title)
    }
}

@MainActor
final class TCPHost: CourseHost {
    let course = CourseID.tcp
    let app: CourseModel

    init(language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        app = try CourseModel(language: language, route: route, launch: launch, study: study)
    }

    func makeRoot() -> AnyView { AnyView(TCPRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.allCheckpoints.contains(where: { $0.id == item }) else { return }
        app.route = .checkpoint(item)
    }

    var location: String? { app.route.key }
    var path: [CourseStep] { app.path }
    func open(step key: String) { app.open(step: key) }
    var screenMenu: MenuContent? { app.screenMenu }
    func courseMenus(_ library: LibraryActions) -> [MenuContent] { [networkMenu] }

    /// Playback for Pocket Network and Sender. Elsewhere its items are disabled, and ⌘↩ runs
    /// checkpoint tests.
    private var networkMenu: MenuContent {
        let lab = app.lab
        let onLab = app.route == .network || app.route == .sender
        return MenuContent(title: app.t("Network", "Rede"), items: [
            .init(lab.playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"), shortcut: .run, enabled: onLab) { lab.togglePlay() },
            .init(app.t("Next Step", "Passo seguinte"), shortcut: KeyboardShortcut(.rightArrow, modifiers: .command), enabled: onLab) { lab.go(lab.step + 1) },
            .init(app.t("Previous Step", "Passo anterior"), shortcut: KeyboardShortcut(.leftArrow, modifiers: .command), enabled: onLab) { lab.go(lab.step - 1) },
            .init(app.t("Jump to Start", "Voltar ao início"), shortcut: KeyboardShortcut(.leftArrow, modifiers: [.command, .option]), enabled: onLab) { lab.go(0) },
        ])
    }

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .checkpoint(let id)? where app.allCheckpoints.contains(where: { $0.id == id }):
            app.route = .checkpoint(id)
        case .reading(let id)? where (app.readings + app.httpReadings).contains(where: { $0.id == id }):
            app.route = .reading(id)
            app.readingJump = anchor
        case .checkpoint?, .reading?, nil:
            break
        case let next?:
            app.route = next
        }
    }

    /// Os checkpoints levam horas: não voltam na revisão.
    func review(item: String, run: ReviewRun) {}

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Overview & Stack Map", "Visão geral e mapa da pilha")) { [app] in app.route = .overview },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.readings.first?.title ?? "")) { [app] in
                if let first = app.readings.first { app.route = .reading(first.id) }
            },
            HelpItem(app.t("HTTP from Scratch: ", "HTTP do zero: ") + (app.httpReadings.first?.title ?? "")) { [app] in
                if let first = app.httpReadings.first { app.route = .reading(first.id) }
            },
            HelpItem(app.t("Stanford CS 144 Website", "Site do CS 144 de Stanford"), url: "https://cs144.github.io/", startsGroup: true),
            HelpItem("Boot.dev: Learn the HTTP Protocol in Go", url: "https://www.boot.dev/courses/learn-http-protocol-golang"),
            HelpItem("RFC 9112: HTTP/1.1", url: "https://www.rfc-editor.org/rfc/rfc9112"),
        ]
    }
}

/// The course with what its screens read from the environment.
private struct TCPRoot: View {
    let app: CourseModel

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.courseFigures, TCPFigures.all)
            .environment(app.lab)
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
                "Deletes the code you wrote in the checkpoints and the challenges you won in English and, in both languages, passed tests, revealed hints and read chapters. The code you wrote in Portuguese stays. This cannot be undone.",
                "Apaga o código que você escreveu nos checkpoints e os desafios vencidos em português e, nos dois idiomas, os testes passados, as dicas vistas e os capítulos lidos. O código que você escreveu em inglês fica. Não dá para desfazer."
            ) + app.language.resetInAppPages)
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .network: NetworkView().figureControls(from: .regular)
        case .sender: SenderView().figureControls(from: .regular)
        case .challenges: ChallengesView().figureControls(from: .regular)
        case .httpClient: HTTPClientView().figureControls(from: .regular)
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
        case .network: NetworkInspector().figureControls(from: .regular)
        case .sender: SenderInspector().figureControls(from: .regular)
        case .challenges: ChallengesInspector().figureControls(from: .regular)
        case .httpClient: HTTPClientInspector().figureControls(from: .regular)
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

    private var breadcrumb: some View {
        let http = app.inHTTPPart
        let (section, title): (String, String) = switch app.route {
        case .overview: ("TCP", app.t("Overview", "Visão geral"))
        case .network: (app.t("Lab", "Laboratório"), app.t("Pocket Network", "Rede de bolso"))
        case .sender: (app.t("Lab", "Laboratório"), app.t("Sender & Retransmission", "Emissor e retransmissão"))
        case .challenges: (app.t("Lab", "Laboratório"), app.t("Challenges", "Desafios"))
        case .httpClient: (app.t("Build HTTP", "Construa o HTTP"), app.t("HTTP Client", "Cliente HTTP"))
        case .checkpoint:
            (http ? app.t("Build HTTP", "Construa o HTTP") : app.t("Build Your Stack", "Construa sua pilha"),
             app.currentCheckpoint.map { "\($0.number) · \($0.title)" } ?? "")
        case .reading:
            (http ? app.t("HTTP from Scratch", "HTTP do zero") : app.t("Fundamentals", "Fundamentos"),
             app.currentReading?.title ?? "")
        }
        let screen: CourseBreadcrumb.Screen = switch app.route {
        case .checkpoint: .checkpoint
        case .reading: .reading
        default: .other
        }
        return CourseBreadcrumb(
            section: section,
            // Os números recomeçam no HTTP: sem a seção, "3" sozinho não diz de qual parte é.
            shortSection: screen == .checkpoint ? (http ? "HTTP" : app.t("Stack", "Pilha")) : nil,
            title: title,
            counter: screen == .reading ? readingCounter : nil,
            screen: screen, width: detailWidth, key: app.route.key
        )
    }
}

struct Sidebar: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            list
                .safeAreaBar(edge: .top, spacing: 4) {
                    VStack(spacing: 2) {
                        CourseSwitcher(.tcp)
                        NetworkHeader()
                    }
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
            Divider().padding(.horizontal, 12)
            progress
        }
        .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
    }

    /// How many pieces, of the stack and of HTTP, have passed every test.
    private var progress: some View {
        let all = app.requiredPieces
        let solved = all.filter { app.progress.progress($0.id).solved }.count
        return SidebarProgress(
            value: Double(solved), total: Double(max(all.count, 1)),
            summary: app.t("\(solved) of \(all.count) pieces", "\(solved) de \(all.count) peças")
        )
    }

    private var list: some View {
        @Bindable var app = app
        return ScrollViewReader { proxy in
            List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
                NavigationLink(value: Route.overview) {
                    SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
                }
                .id(Route.overview)
                SidebarGroup(app.t("Fundamentals", "Fundamentos")) {
                    chapters(app.readings)
                }
                SidebarGroup(app.t("Build Your Stack", "Construa sua pilha")) {
                    ForEach(app.book.checkpoints) { checkpoint in
                        NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                            CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                        }
                        .id(Route.checkpoint(checkpoint.id))
                    }
                }
                SidebarGroup(app.t("Lab", "Laboratório")) {
                    NavigationLink(value: Route.network) {
                        SidebarLabel(title: app.t("Pocket Network", "Rede de bolso"), symbol: "point.3.connected.trianglepath.dotted")
                    }
                    .id(Route.network)
                    NavigationLink(value: Route.sender) {
                        SidebarLabel(title: app.t("Sender & Retransmission", "Emissor e retransmissão"), symbol: "chart.xyaxis.line")
                    }
                    .id(Route.sender)
                    NavigationLink(value: Route.challenges) {
                        Label {
                            HStack {
                                Text(app.t("Challenges", "Desafios"))
                                Spacer()
                                Text("\(app.challenges.wonCount)/\(app.challenges.challenges.count)")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .rowTint(app.challenges.wonCount > 0 ? Theme.pass : Theme.secondary)
                            }
                        } icon: {
                            Image(systemName: "flag.checkered").whiteWhenSelected()
                        }
                        .whiteWhenSelected()
                    }
                    .id(Route.challenges)
                }
                SidebarGroup(app.t("HTTP from Scratch", "HTTP do zero")) {
                    chapters(app.httpReadings)
                }
                SidebarGroup(app.t("Build HTTP", "Construa o HTTP")) {
                    ForEach(app.httpBook.checkpoints) { checkpoint in
                        NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                            CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                        }
                        .id(Route.checkpoint(checkpoint.id))
                    }
                    NavigationLink(value: Route.httpClient) {
                        SidebarLabel(title: app.t("HTTP Client", "Cliente HTTP"), symbol: "paperplane")
                    }
                    .id(Route.httpClient)
                }
                SidebarGroup(app.t("Beyond CS 144 (Optional)", "Além do CS 144 (opcional)")) {
                    ForEach(app.beyondBook.checkpoints) { checkpoint in
                        NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                            CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                        }
                        .id(Route.checkpoint(checkpoint.id))
                    }
                }
            }
            .listStyle(.sidebar)
            .sidebarAutoScroll(proxy: proxy, route: app.route)
        }
    }

    private func chapters(_ list: [Reading]) -> some View {
        ForEach(Array(list.enumerated()), id: \.element.id) { i, reading in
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
                    Image(systemName: "\(i + 1).circle").whiteWhenSelected()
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

/// Below the course picker: the pocket network and active scenario.
private struct NetworkHeader: View {
    @Environment(CourseModel.self) private var app
    @Environment(NetworkLab.self) private var lab

    var body: some View {
        HStack(spacing: 10) {
            // The network, not the course badge right above it.
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.brand)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.t("pocket-network", "rede-de-bolso")).font(.body.weight(.semibold).monospaced())
                Text(app.t("Scenario: ", "Cenário: ") + lab.title(of: lab.scenario))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .help(app.t(
            "4 nodes and 3 links: ana and bia on the LAN, router r1, web, and the ISP",
            "4 nós e 3 enlaces: ana e bia na LAN, o roteador r1, web e o provedor"
        ))
        .accessibilityElement(children: .combine)
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
    }
}
