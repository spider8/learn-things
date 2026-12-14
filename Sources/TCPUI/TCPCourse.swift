import LearnCore
import LearnUI
import SwiftUI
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
            let name = part == .tcp ? "TCP" : "HTTP"
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).map {
                CoursePlace(route: Route.reading($0.id).key, title: $0.title, place: name)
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
        return (tcp + http).map { StudyItem(id: $0.id, title: $0.title, review: .never) }
    }

    /// Pieces built: the checkpoints of both parts, TCP and HTTP.
    static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let resources = StackSources.resourceDirectory
        guard let tcp = try? CheckpointBook.items(from: resources, language: language),
              let http = try? CheckpointBook.items(from: resources, part: .http, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let all = tcp + http
        let tally = ProgressTally(items: all.map(\.id), progressFile: ProgressStore.defaultURL(for: language), under: "checkpoints")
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

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .checkpoint(let id)? where app.allCheckpoints.contains(where: { $0.id == id }):
            app.route = .checkpoint(id)
        case .reading(let id)? where (app.readings + app.httpReadings).contains(where: { $0.id == id }):
            app.route = .reading(id)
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

/// The course with what its screens read from the environment, and the Network menu while it is open.
private struct TCPRoot: View {
    let app: CourseModel

    var body: some View {
        ContentView()
            .environment(app)
            .environment(app.lab)
            .focusedSceneValue(\.courseMenus, [networkMenu])
    }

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
}

struct ContentView: View {
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    /// Below this, the breadcrumb drops its section so the checkpoint's Test button stays in the
    /// toolbar instead of moving to the overflow menu.
    @State private var narrowDetail = false

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: Bool.self) { $0.size.width < 640 } action: { narrowDetail = $0 }
        }
        .inspector(isPresented: $showInspector) {
            inspector
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { inspectorToggle }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .toolbar {
            if let nav = stepNavigation {
                ToolbarItemGroup(placement: .navigation) {
                    Button(action: nav.goPrevious) {
                        Label(nav.previousLabel, systemImage: "chevron.left")
                    }
                    .disabled(nav.previousTitle == nil)
                    .help(nav.previousHelp)
                    .accessibilityLabel(nav.previousLabel)

                    Button(action: nav.goNext) {
                        Label(nav.nextLabel, systemImage: "chevron.right")
                    }
                    .disabled(nav.nextTitle == nil)
                    .help(nav.nextHelp)
                    .accessibilityLabel(nav.nextLabel)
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
                "Deletes your English progress: the code you wrote in the checkpoints, passed tests, revealed hints, read chapters, and won challenges. This cannot be undone.",
                "Apaga o progresso em português: o código que você escreveu nos checkpoints, os testes passados, as dicas vistas, os capítulos lidos e os desafios vencidos. Não dá para desfazer."
            ))
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .network: NetworkView()
        case .sender: SenderView()
        case .challenges: ChallengesView()
        case .httpClient: HTTPClientView()
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointView(session: app.session(checkpoint))
                    .id("\(checkpoint.id)-\(app.language.rawValue)")
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingView(reading: reading).id("\(reading.id)-\(app.language.rawValue)")
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .overview: OverviewInspector()
        case .network: NetworkInspector()
        case .sender: SenderInspector()
        case .challenges: ChallengesInspector()
        case .httpClient: HTTPClientInspector()
        case .checkpoint:
            if let checkpoint = app.currentCheckpoint {
                CheckpointInspector(session: app.session(checkpoint))
                    .id("\(checkpoint.id)-\(app.language.rawValue)")
            }
        case .reading:
            if let reading = app.currentReading {
                ReadingInspector(reading: reading).id("\(reading.id)-\(app.language.rawValue)")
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
            let book = app.book(for: cp.part)
            let prev = book.previous(before: cp.id)
            let next = book.next(after: cp.id)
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
            let chapters = app.chapters(with: reading)
            let index = chapters.firstIndex(of: reading) ?? 0
            let prev = index > 0 ? chapters[index - 1] : nil
            let next = index + 1 < chapters.count ? chapters[index + 1] : nil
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

    private var breadcrumb: some View {
        let isCheckpoint: Bool = if case .checkpoint = app.route { true } else { false }
        let hideSection = narrowDetail && isCheckpoint
        let (section, title, counter): (String, String, String?) = switch app.route {
        case .overview: ("TCP", app.t("Overview", "Visão geral"), nil)
        case .network: (app.t("Lab", "Laboratório"), app.t("Pocket Network", "Rede de bolso"), nil)
        case .sender: (app.t("Lab", "Laboratório"), app.t("Sender & Retransmission", "Emissor e retransmissão"), nil)
        case .challenges: (app.t("Lab", "Laboratório"), app.t("Challenges", "Desafios"), nil)
        case .httpClient: (app.t("Build HTTP", "Construa o HTTP"), app.t("HTTP Client", "Cliente HTTP"), nil)
        case .checkpoint:
            (app.inHTTPPart ? app.t("Build HTTP", "Construa o HTTP") : app.t("Build Your Stack", "Construa sua pilha"),
             app.currentCheckpoint.map { cp in
                 let prefix = hideSection ? (app.inHTTPPart ? "HTTP · " : app.t("Stack · ", "Pilha · ")) : ""
                 return "\(prefix)\(cp.number) · \(cp.title)"
             } ?? "",
             nil)
        case .reading:
            (app.inHTTPPart ? app.t("HTTP from Scratch", "HTTP do zero") : app.t("Fundamentals", "Fundamentos"),
             app.currentReading?.title ?? "",
             readingCounter)
        }
        return HStack(spacing: 6) {
            if !hideSection {
                Text(section).foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            }
            Text(title).fontWeight(.semibold)
            if let counter {
                Text(counter)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .padding(.leading, 4)
            }
        }
        .font(.body)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 6)
        // A new identity makes the toolbar measure the item again when the window grows back;
        // otherwise it keeps the narrow width and truncates the section.
        .id("\(hideSection)-\(app.route.key)")
    }

    private var inspectorToggle: some View {
        let label = showInspector
            ? app.t("Hide Inspector", "Esconder o painel")
            : app.t("Show Inspector", "Mostrar o painel")
        return Button { showInspector.toggle() } label: {
            Label(label, systemImage: "sidebar.right")
        }
        .labelStyle(.iconOnly)
        .accessibilityLabel(label)
        .help(showInspector
              ? app.t("Hide inspector (⌥⌘0)", "Esconder o painel (⌥⌘0)")
              : app.t("Show inspector (⌥⌘0)", "Mostrar o painel (⌥⌘0)"))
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
        let all = app.allCheckpoints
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
                Section(app.t("Fundamentals", "Fundamentos")) {
                    chapters(app.readings)
                }
                Section(app.t("Build Your Stack", "Construa sua pilha")) {
                    ForEach(app.book.checkpoints) { checkpoint in
                        NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                            CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                        }
                        .id(Route.checkpoint(checkpoint.id))
                    }
                }
                Section(app.t("Lab", "Laboratório")) {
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
                Section(app.t("HTTP from Scratch", "HTTP do zero")) {
                    chapters(app.httpReadings)
                }
                Section(app.t("Build HTTP", "Construa o HTTP")) {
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
                        Text(reading.title).lineLimit(1)
                        Spacer(minLength: 4)
                        if app.progress.isRead(reading.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .rowTint(Theme.pass)
                                .accessibilityLabel(app.t("read", "lido"))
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
    let checkpoint: Checkpoint
    let progress: CheckpointProgress

    var body: some View {
        Label {
            HStack(spacing: 6) {
                Text(checkpoint.title).lineLimit(1)
                Spacer(minLength: 4)
                if progress.solved {
                    Image(systemName: "checkmark.circle.fill").rowTint(Theme.pass)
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
