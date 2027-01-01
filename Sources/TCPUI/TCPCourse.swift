import LearnCore
import LearnUI
import SwiftUI
import PieceCore
import PieceUI
import TCPCore

/// The networking course inside Learn Things. Its id is still `tcp`, the name it was born with.
public enum TCPCourse {
    public static let entry = CourseEntry(id: .tcp, open: { language, route, launch, study in
        UnavailableCourseHost.open(.tcp, language: language) { try TCPHost(language: language, route: route, launch: launch, study: study) }
    }, summary: summary(_:), seed: { StudySeed.read(.tcp, under: "checkpoints") }, items: items(_:),
       search: { TCPSearch.documents(from: StackSources.resourceDirectory, language: $0) }, places: places(_:))

    static func places(_ language: AppLanguage) -> [CoursePlace] {
        let resources = StackSources.resourceDirectory
        let parts = Part.allCases.flatMap { part in
            let name = part == .http ? "HTTP" : part == .tcp || part == .beyond ? "TCP" : part.shortTitle(language)
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.reading($0.id).key, title: $0.title, place: name, sections: CourseSection.markdown($0.text))
            }
            let checkpoints = ((try? CheckpointBook.items(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.checkpoint($0.id).key, title: $0.title, place: name)
            }
            return readings + checkpoints
        }
        let tools = [
            CoursePlace(route: Route.path.key, title: language.t("Full Path", "Caminho completo")),
            CoursePlace(route: Route.network.key, title: language.t("Pocket Network", "Rede de bolso")),
            CoursePlace(route: Route.sender.key, title: language.t("Sender & Retransmission", "Emissor e retransmissão")),
            CoursePlace(route: Route.challenges.key, title: language.t("Challenges", "Desafios")),
            CoursePlace(route: Route.httpClient.key, title: language.t("HTTP Client", "Cliente HTTP")),
        ]
        return [CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral"))] + parts + tools
    }

    /// Checkpoints do not come back in review: each one takes hours.
    static func items(_ language: AppLanguage) -> [StudyItem] {
        let resources = StackSources.resourceDirectory
        return Part.allCases.flatMap { (try? CheckpointBook.items(from: resources, part: $0, language: language)) ?? [] }
            .map { StudyItem(id: $0.id, title: $0.title, review: .never) }
    }

    /// Pieces built, from the driver to HTTP. The optional ones do not count toward the course.
    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let resources = StackSources.resourceDirectory
        guard let all = try? Part.required.flatMap({ try CheckpointBook.items(from: resources, part: $0, language: language) }) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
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

    func view(of part: CoursePart) -> AnyView { AnyView(TCPRoot(app: app, part: part)) }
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

    /// Playback for the Pocket Network, the Sender and the full path. Elsewhere its items are disabled, and
    /// ⌘↩ runs checkpoint tests.
    private var networkMenu: MenuContent {
        let onPath = app.route == .path
        let player = onPath ? app.pathLab.player : app.lab.player
        let ready = onPath ? !app.pathLab.loading : (app.route == .network || app.route == .sender) && app.lab.ready
        return MenuContent(title: app.t("Network", "Rede"), items: [
            .init(player.playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"), shortcut: .run, enabled: ready) { player.toggle() },
            .init(app.t("Next Step", "Passo seguinte"), shortcut: KeyboardShortcut(.rightArrow, modifiers: .command), enabled: ready) { player.go(player.step + 1) },
            .init(app.t("Previous Step", "Passo anterior"), shortcut: KeyboardShortcut(.leftArrow, modifiers: .command), enabled: ready) { player.go(player.step - 1) },
            .init(app.t("Jump to Start", "Voltar ao início"), shortcut: KeyboardShortcut(.leftArrow, modifiers: [.command, .option]), enabled: ready) { player.go(0) },
        ])
    }

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .checkpoint(let id)? where app.allCheckpoints.contains(where: { $0.id == id }):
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

    /// Checkpoints take hours: they don't come back in review.
    func review(item: String, run: ReviewRun) {}

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Overview & Stack Map", "Visão geral e mapa da pilha")) { [app] in app.route = .overview },
            chapter(.driver), chapter(.tcp), chapter(.http),
            HelpItem(app.t("Stanford CS 144 Website", "Site do CS 144 de Stanford"), url: "https://cs144.github.io/", startsGroup: true),
            HelpItem("Boot.dev: Learn the HTTP Protocol in Go", url: "https://www.boot.dev/courses/learn-http-protocol-golang"),
            HelpItem("RFC 9112: HTTP/1.1", url: "https://www.rfc-editor.org/rfc/rfc9112"),
        ]
    }

    /// The first chapter of a part.
    private func chapter(_ part: Part) -> HelpItem {
        let first = app.readings(part).first
        return HelpItem(part.chaptersTitle(app.language) + ": " + (first?.title ?? "")) { [app] in
            if let first { app.route = .reading(first.id) }
        }
    }
}

/// The course with what its screens read from the environment.
private struct TCPRoot: View {
    let app: CourseModel
    let part: CoursePart

    var body: some View {
        ContentView(part: part)
            .environment(app)
            .environment(\.courseFigures, TCPFigures.all)
            .environment(app.lab)
    }
}

struct ContentView: View {
    @Environment(CourseModel.self) private var app
    let part: CoursePart

    var body: some View {
        switch part {
        case .sidebar: Sidebar()
        case .screen:
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
                    Button(app.t("Reset", "Zerar"), role: .destructive) { app.resetProgress() }
                    Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
                } message: {
                    Text(app.t(
                        "Deletes the code you wrote in the checkpoints and the challenges you won in English and, in both languages, passed tests, revealed hints and read chapters. The code you wrote in Portuguese stays. This cannot be undone.",
                        "Apaga o código que você escreveu nos checkpoints e os desafios vencidos em português e, nos dois idiomas, os testes passados, as dicas vistas e os capítulos lidos. O código que você escreveu em inglês fica. Não dá para desfazer."
                    ) + app.language.resetInAppPages)
                }
        case .inspector: inspector
        case .path(let width): breadcrumb(width)
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .path: PathView().figureControls(from: .regular)
        case .network: NetworkView().figureControls(from: .regular)
        case .sender: SenderView().figureControls(from: .regular)
        case .challenges: ChallengesView().figureControls(from: .regular)
        case .httpClient: HTTPClientView().figureControls(from: .regular)
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointView(session: app.session(checkpoint))
                    .id(checkpoint.id)
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingView(reading: reading, course: app).id(reading.id)
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .overview: OverviewInspector()
        case .path: PathInspector().figureControls(from: .regular)
        case .network: NetworkInspector().figureControls(from: .regular)
        case .sender: SenderInspector().figureControls(from: .regular)
        case .challenges: ChallengesInspector().figureControls(from: .regular)
        case .httpClient: HTTPClientInspector().figureControls(from: .regular)
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointInspector(session: app.session(checkpoint))
                    .id(checkpoint.id)
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingInspector(reading: reading, course: app).id(reading.id)
            }
        }
    }

    private var readingCounter: String? {
        guard let reading = app.currentReading else { return nil }
        let chapters = app.chapters(with: reading)
        let idx = (chapters.firstIndex(of: reading) ?? 0) + 1
        return app.t("\(idx) of \(chapters.count)", "\(idx) de \(chapters.count)")
    }

    private func breadcrumb(_ width: CGFloat) -> some View {
        let part = app.currentPart ?? .tcp
        let lab = app.t("Lab", "Laboratório")
        let (section, title): (String, String) = switch app.route {
        case .overview: (CourseID.tcp.title(app.language), app.t("Overview", "Visão geral"))
        case .path: (lab, app.t("Full Path", "Caminho completo"))
        case .network: (lab, app.t("Pocket Network", "Rede de bolso"))
        case .sender: (lab, app.t("Sender & Retransmission", "Emissor e retransmissão"))
        case .challenges: (lab, app.t("Challenges", "Desafios"))
        case .httpClient: (Part.http.piecesTitle(app.language), app.t("HTTP Client", "Cliente HTTP"))
        case .checkpoint: (part.piecesTitle(app.language), app.currentCheckpoint.map { "\($0.number) · \($0.title)" } ?? "")
        case .reading: (part.chaptersTitle(app.language), app.currentReading?.title ?? "")
        }
        let screen: CourseBreadcrumb.Screen = switch app.route {
        case .checkpoint: .checkpoint
        case .reading: .reading
        default: .other
        }
        return CourseBreadcrumb(
            section: section,
            // The numbers start over in each part: without the section, "3" alone does not say which.
            shortSection: screen == .checkpoint ? part.shortTitle(app.language) : nil,
            title: title,
            counter: screen == .reading ? readingCounter : nil,
            screen: screen, width: width, key: app.route.key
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
    }

    /// How many pieces, from the driver to HTTP, have passed every test.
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
                group(.bits)
                group(.driver)
                group(.wire)
                group(.tcp)
                SidebarGroup(app.t("Lab", "Laboratório")) {
                    NavigationLink(value: Route.path) {
                        SidebarLabel(title: app.t("Full Path", "Caminho completo"), symbol: "cable.connector")
                    }
                    .id(Route.path)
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
                group(.http) {
                    NavigationLink(value: Route.httpClient) {
                        SidebarLabel(title: app.t("HTTP Client", "Cliente HTTP"), symbol: "paperplane")
                    }
                    .id(Route.httpClient)
                }
                group(.beyond)
            }
            .listStyle(.sidebar)
            .sidebarAutoScroll(proxy: proxy, route: app.route)
        }
    }

    /// The chapters of a part and, below them, its pieces.
    @ViewBuilder private func group(_ part: Part, @ViewBuilder tools: () -> some View = { EmptyView() }) -> some View {
        if !app.readings(part).isEmpty {
            SidebarGroup(part.chaptersTitle(app.language)) { chapters(app.readings(part)) }
        }
        SidebarGroup(part.piecesTitle(app.language)) {
            ForEach(app.book(part).checkpoints) { checkpoint in
                NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                    CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                }
                .id(Route.checkpoint(checkpoint.id))
            }
            tools()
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
                    Image(systemName: "checkmark.circle.fill").rowTint(Theme.pass).accessibilityLabel(lang.t("solved", "resolvido")).accessibilityRemoveTraits(.isSelected)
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
                Text("pocket-network").font(.body.weight(.semibold).monospaced())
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
