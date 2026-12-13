import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// The TCP course inside Learn Things.
public enum TCPCourse {
    public static let entry = CourseEntry(id: .tcp, open: { TCPHost(language: $0, route: $1) }, summary: summary(_:))

    /// Pieces built: the checkpoints of both parts, TCP and HTTP.
    @MainActor static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("pieces", "peças")
        let resources = StackSources.resourceDirectory
        guard let sources = try? StackSources.load(from: resources),
              let tcp = try? CheckpointBook.load(from: resources, sources: sources, language: language),
              let http = try? CheckpointBook.load(from: resources, sources: sources, part: .http, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let all = tcp.checkpoints + http.checkpoints
        let progress = ProgressStore(url: ProgressStore.defaultURL(for: language))
        let solved = all.filter { progress.progress($0.id).solved }
        let next = all.first { !progress.progress($0.id).solved }
        return CourseSummary(done: solved.count, total: all.count, unit: unit, next: next?.title)
    }
}

@MainActor
final class TCPHost: CourseHost {
    let course = CourseID.tcp
    let app: AppModel

    init(language: AppLanguage, route: String?) {
        app = AppModel(language: language, route: route)
    }

    func makeRoot() -> AnyView { AnyView(TCPRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func requestReset() { app.confirmingReset = true }

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Overview & Stack Map", "Visão geral e mapa da pilha")) { [app] in app.route = .welcome },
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
    let app: AppModel
    @AppStorage("textScale") private var textScale = 1.0

    var body: some View {
        ContentView()
            .environment(app)
            .environment(app.lab)
            .environment(\.textScale, textScale)
            .environment(\.appLanguage, app.language)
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
    @Environment(AppModel.self) private var app
    @AppStorage("showInspector") private var showInspector = true
    /// Below this, the breadcrumb drops its section so the checkpoint's Test button stays in the
    /// toolbar instead of moving to the overflow menu.
    @State private var narrowDetail = false

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: Bool.self) { $0.size.width < 640 } action: { narrowDetail = $0 }
        }
        .inspector(isPresented: $showInspector) {
            inspector
                .inspectorColumnWidth(min: 280, ideal: 330, max: 440)
                .background { BehindWindowMaterial().ignoresSafeArea() }
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { inspectorToggle }
                }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) { breadcrumb }
                .sharedBackgroundVisibility(.hidden)
        }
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
        case .welcome: WelcomeView()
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
        case .welcome: WelcomeInspector()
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

    private var breadcrumb: some View {
        let (section, title): (String, String) = switch app.route {
        case .welcome: ("TCP", app.t("Overview", "Visão geral"))
        case .network: (app.t("Lab", "Laboratório"), app.t("Pocket Network", "Rede de bolso"))
        case .sender: (app.t("Lab", "Laboratório"), app.t("Sender & Retransmission", "Emissor e retransmissão"))
        case .challenges: (app.t("Lab", "Laboratório"), app.t("Challenges", "Desafios"))
        case .httpClient: (app.t("Build HTTP", "Construa o HTTP"), app.t("HTTP Client", "Cliente HTTP"))
        case .checkpoint:
            (app.inHTTPPart ? app.t("Build HTTP", "Construa o HTTP") : app.t("Build Your Stack", "Construa sua pilha"),
             app.currentCheckpoint.map { "\($0.number) · \($0.title)" } ?? "")
        case .reading:
            (app.inHTTPPart ? app.t("HTTP from Scratch", "HTTP do zero") : app.t("Fundamentals", "Fundamentos"),
             app.currentReading?.title ?? "")
        }
        return HStack(spacing: 6) {
            if !narrowDetail {
                Text(section).foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            }
            Text(title).fontWeight(.semibold)
        }
        .font(.body)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 6)
        // A new identity makes the toolbar measure the item again when the window grows back;
        // otherwise it keeps the narrow width and truncates the section.
        .id(narrowDetail)
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(showInspector
                  ? app.t("Hide Inspector", "Esconder o painel")
                  : app.t("Show Inspector", "Mostrar o painel"),
                  systemImage: "sidebar.right")
        }
        .labelStyle(.iconOnly)
        .help(showInspector
              ? app.t("Hide inspector (⌥⌘0)", "Esconder o painel (⌥⌘0)")
              : app.t("Show inspector (⌥⌘0)", "Mostrar o painel (⌥⌘0)"))
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var app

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
            ProgressFooter()
        }
        .navigationSplitViewColumnWidth(min: 270, ideal: 288, max: 340)
    }

    private var list: some View {
        @Bindable var app = app
        return List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
            NavigationLink(value: Route.welcome) {
                SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
            }
            Section(app.t("Fundamentals", "Fundamentos")) {
                chapters(app.readings)
            }
            Section(app.t("Build Your Stack", "Construa sua pilha")) {
                ForEach(app.book.checkpoints) { checkpoint in
                    NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                        CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                    }
                }
            }
            Section(app.t("Lab", "Laboratório")) {
                NavigationLink(value: Route.network) {
                    SidebarLabel(title: app.t("Pocket Network", "Rede de bolso"), symbol: "point.3.connected.trianglepath.dotted")
                }
                NavigationLink(value: Route.sender) {
                    SidebarLabel(title: app.t("Sender & Retransmission", "Emissor e retransmissão"), symbol: "chart.xyaxis.line")
                }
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
            }
            Section(app.t("HTTP from Scratch", "HTTP do zero")) {
                chapters(app.httpReadings)
            }
            Section(app.t("Build HTTP", "Construa o HTTP")) {
                ForEach(app.httpBook.checkpoints) { checkpoint in
                    NavigationLink(value: Route.checkpoint(checkpoint.id)) {
                        CheckpointRow(checkpoint: checkpoint, progress: app.progress.progress(checkpoint.id))
                    }
                }
                NavigationLink(value: Route.httpClient) {
                    SidebarLabel(title: app.t("HTTP Client", "Cliente HTTP"), symbol: "paperplane")
                }
            }
        }
        .listStyle(.sidebar)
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

private struct SidebarLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

private struct RowTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

private extension View {
    func rowTint(_ color: Color) -> some View { modifier(RowTint(color: color)) }
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
}

/// How many pieces, of the stack and of HTTP, have passed every test.
private struct ProgressFooter: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let all = app.allCheckpoints
        let total = all.count
        let solved = all.filter { app.progress.progress($0.id).solved }.count
        let progressText = app.t("\(solved) of \(total) pieces", "\(solved) de \(total) peças")
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(app.t("Progress", "Progresso"))
                Spacer()
                Text(progressText).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            ProgressView(value: Double(solved), total: Double(max(total, 1)))
                .accessibilityLabel(app.t("Progress", "Progresso"))
                .accessibilityValue(progressText)
                .tint(Theme.pass)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

/// Below the course picker: the pocket network and active scenario.
private struct NetworkHeader: View {
    @Environment(AppModel.self) private var app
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
                Text(app.t("Scenario: ", "Cenário: ") + lab.scenario.title(language: app.language))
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
