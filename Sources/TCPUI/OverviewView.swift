import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import TCPCore

/// Overview: the stack map showing which pieces are yours, and shortcuts to continue.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heroHeader
                VStack(alignment: .leading, spacing: 20) {
                    continueCard
                    StackMap()
                    StatusLegend()
                    Label(app.texts.overview.noCheckpoint4, systemImage: "info.circle")
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    shortcuts
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .heroUnderToolbar()
        .task { await app.lab.loadIfStale() }
    }

    /// Top hero banner tinted with TCP's course color and `.backgroundExtensionEffect()`,
    /// giving color depth under the Liquid Glass sidebar in both appearances.
    private var heroHeader: some View {
        let washOpacity = scheme == .dark ? 0.22 : 0.14
        let all = app.requiredCheckpoints
        let solved = all.filter { app.progress.progress($0.id).solved }.count
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: CourseID.tcp.color.opacity(washOpacity), location: 0),
                    .init(color: CourseID.tcp.color.opacity(washOpacity * 0.45), location: 0.55),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 10) {
                Text(CourseID.tcp.title(app.language))
                    .font(Theme.display(min(scale, 1.45)))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                Text(CourseID.tcp.tagline(app.language))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(value: Double(solved), total: Double(max(all.count, 1)), tint: CourseID.tcp.color, height: 6)
                        .frame(maxWidth: 220)
                    Text(app.t("\(solved) of \(all.count) pieces built", "\(solved) de \(all.count) peças construídas"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 28)
            .padding(.top, 74)
            .padding(.bottom, 20)
            .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// A `Grid` rather than `LazyVGrid` so every card in a row matches height.
    private var shortcuts: some View {
        let text = app.texts.overview.shortcuts
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                fundamentals
                ShortcutCard(
                    course: .tcp,
                    symbol: "point.3.connected.trianglepath.dotted",
                    title: app.t("Pocket Network", "Rede de bolso"),
                    text: text.network
                ) { app.route = .network }
            }
            GridRow {
                ShortcutCard(
                    course: .tcp,
                    symbol: "chart.xyaxis.line",
                    title: app.t("Sender & Retransmission", "Emissor e retransmissão"),
                    text: text.sender
                ) { app.route = .sender }
                ShortcutCard(
                    course: .tcp,
                    symbol: "flag.checkered",
                    title: app.t(
                        "Challenges · \(app.challenges.wonCount) of \(app.challenges.challenges.count)",
                        "Desafios · \(app.challenges.wonCount) de \(app.challenges.challenges.count)"
                    ),
                    text: text.challenges
                ) { app.route = .challenges }
            }
            GridRow {
                httpPart
                ShortcutCard(
                    course: .tcp,
                    symbol: "paperplane",
                    title: app.t("HTTP Client", "Cliente HTTP"),
                    text: text.httpClient
                ) { app.route = .httpClient }
            }
            GridRow { beyondPart.gridCellColumns(2) }
        }
    }

    private var beyondPart: some View {
        let pieces = app.beyondBook.checkpoints
        let solved = pieces.filter { app.progress.progress($0.id).solved }.count
        return ShortcutCard(
            course: .tcp,
            symbol: "plus.circle",
            title: app.t(
                "Beyond CS 144 · \(solved) of \(pieces.count) optional pieces",
                "Além do CS 144 · \(solved) de \(pieces.count) peças opcionais"
            ),
            text: app.texts.overview.shortcuts.beyond
        ) {
            if let piece = pieces.first(where: { !app.progress.progress($0.id).solved }) ?? pieces.first {
                app.route = .checkpoint(piece.id)
            }
        }
    }

    private var httpPart: some View {
        let pieces = app.httpBook.checkpoints
        let solved = pieces.filter { app.progress.progress($0.id).solved }.count
        let next = app.httpReadings.first { !app.progress.isRead($0.id) }
        return ShortcutCard(
            course: .tcp,
            symbol: "globe",
            title: app.t(
                "HTTP from Scratch · \(solved) of \(pieces.count) pieces",
                "HTTP do zero · \(solved) de \(pieces.count) peças"
            ),
            text: app.texts.overview.shortcuts.http
        ) {
            if let next {
                app.route = .reading(next.id)
            } else if let piece = app.nextHTTPCheckpoint ?? pieces.first {
                app.route = .checkpoint(piece.id)
            }
        }
    }

    @ViewBuilder private var continueCard: some View {
        if let next = app.nextCheckpoint {
            let saved = app.progress.progress(next.id)
            ShortcutCard(
                course: .tcp,
                symbol: "arrow.right.circle.fill",
                title: app.progress.hasStarted
                    ? app.t("Continue: \(next.title)", "Continuar: \(next.title)")
                    : app.t("Start: \(next.title)", "Começar: \(next.title)"),
                text: saved.total > 0 && !saved.solved
                    ? app.t(
                        "\(saved.passed) of \(saved.total) tests passing. \(next.concept.prefix(1).uppercased() + next.concept.dropFirst()).",
                        "\(saved.passed) de \(saved.total) testes passando. \(next.concept.prefix(1).uppercased() + next.concept.dropFirst())."
                    )
                    : "Checkpoint \(next.number): \(next.concept).",
                prominent: true
            ) { app.route = .checkpoint(next.id) }
        } else if let next = app.nextHTTPCheckpoint {
            ShortcutCard(
                course: .tcp,
                symbol: "arrow.right.circle.fill",
                title: app.t("The stack is yours. Next, HTTP: \(next.title)", "A pilha é sua. Agora o HTTP: \(next.title)"),
                text: "HTTP \(next.number): \(next.concept).",
                prominent: true
            ) { app.route = .checkpoint(next.id) }
        } else {
            ShortcutCard(
                course: .tcp,
                symbol: "checkmark.seal.fill",
                title: app.t("The stack and the server are yours", "A pilha e o servidor são seus"),
                text: app.t(
                    "All \(app.requiredCheckpoints.count) pieces passed every test. Turn on My pieces in the HTTP Client and watch a page cross your whole stack.",
                    "As \(app.requiredCheckpoints.count) peças passaram em todos os testes. Ligue Minhas peças no Cliente HTTP e veja uma página atravessar a sua pilha inteira."
                ),
                prominent: true
            ) { app.route = .httpClient }
        }
    }

    private var fundamentals: some View {
        let read = app.readings.filter { app.progress.isRead($0.id) }.count
        let next = app.readings.first { !app.progress.isRead($0.id) } ?? app.readings.first
        return ShortcutCard(
            course: .tcp,
            symbol: "book",
            title: app.t(
                "Fundamentals · \(read) of \(app.readings.count) read",
                "Fundamentos · \(read) de \(app.readings.count) lidos"
            ),
            text: app.texts.overview.shortcuts.fundamentals
        ) {
            if let next { app.route = .reading(next.id) }
        }
    }
}

/// Host layers on ana and web on the left; the router in the middle on the right.
private struct StackMap: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @State private var width = CGFloat.infinity

    var body: some View {
        let mine = app.book.checkpoints.filter { app.status($0).isMine }.count
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(app.t("Your stack map", "Mapa da sua pilha"))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(Stage.text)
                Spacer()
                Text(app.t(
                    "\(mine) of \(app.book.checkpoints.count) pieces are yours",
                    "\(mine) de \(app.book.checkpoints.count) peças são suas"
                ))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                    .foregroundStyle(mine > 0 ? Theme.pass : Stage.muted)
            }
            if width >= 640 {
                HStack(alignment: .top, spacing: 16) {
                    ends.frame(maxWidth: .infinity)
                    middle.frame(width: 270 * min(scale, LinksMap.maxScale))
                }
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ends
                    middle
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(18)
        .stage()
    }

    private var ends: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(app.t("On ana and web", "Em ana e em web"), color: Stage.muted)
            AppLayer(role: app.texts.overview.application)
            layer("bytestream")
            layer("reassembler")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    layer("receiver")
                    layer("sender")
                }
                VStack(spacing: 6) {
                    layer("receiver")
                    layer("sender")
                }
            }
            layer("interface")
        }
    }

    private var middle: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(app.t("In the middle", "No meio do caminho"), color: Stage.muted)
            layer("router")
            RouteTableMini()
            Spacer(minLength: 8)
            LabelText(app.t("Links", "Fios"), color: Stage.muted)
            LinksMap().frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func layer(_ id: String) -> some View {
        if let checkpoint = app.book.checkpoint(id: id) {
            LayerButton(checkpoint: checkpoint, status: app.status(checkpoint), selected: app.mapPiece == id) {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.2)) { app.mapPiece = id }
            }
        }
    }
}

private struct AppLayer: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let role: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(lang.t("Application", "Aplicação"))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Stage.text)
                Text(role)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Stage.muted)
            }
            Spacer()
            Text(lang.t("built-in", "do curso"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: .semibold))
                .foregroundStyle(Stage.muted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Stage.node.opacity(0.65), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Stage.nodeBorder.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }
}

private struct LayerButton: View {
    @Environment(\.textScale) private var scale
    let checkpoint: Checkpoint
    let status: PieceStatus
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(checkpoint.title)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Stage.text)
                    Text("\(checkpoint.role ?? checkpoint.concept) · checkpoint \(checkpoint.number)")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Stage.muted)
                }
                .lineLimit(1)
                Spacer(minLength: 6)
                StatusBadge(status: status)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Stage.node, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                    .strokeBorder(selected ? Theme.link : Stage.nodeBorder, lineWidth: selected ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(checkpoint.concept)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// r1's routing table, matching the engine's routes.
private struct RouteTableMini: View {
    @Environment(NetworkLab.self) private var lab

    var body: some View {
        let routes = lab.simulation?.topology.routes ?? []
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(routes.sorted { $0.length > $1.length }.enumerated()), id: \.offset) { _, route in
                HStack {
                    Text("\(route.prefix)/\(route.length)")
                    Spacer()
                    Text(lab.simulation?.topology.iface(route.iface, of: "r1")?.name ?? "eth\(route.iface)")
                        .foregroundStyle(Stage.muted)
                }
            }
        }
        .font(.subheadline.monospaced())
        .foregroundStyle(Stage.address)
        .padding(10)
        .background(Stage.node.opacity(0.7), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

/// The links of the pocket network: the LAN around its hub, and r1's two lines out.
private struct LinksMap: View {
    static let maxScale: CGFloat = 1.15
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let s = min(scale, Self.maxScale)
        let ana = CGPoint(x: 24, y: 16), bia = CGPoint(x: 24, y: 70), hub = CGPoint(x: 72, y: 43)
        let r1 = CGPoint(x: 134, y: 43), web = CGPoint(x: 226, y: 16), isp = CGPoint(x: 226, y: 70)
        ZStack {
            wire([ana, hub, r1], s).stroke(Stage.wire, lineWidth: 2)
            wire([bia, hub], s).stroke(Stage.wire, lineWidth: 2)
            wire([r1, web], s).stroke(Stage.wire, lineWidth: 2)
            wire([r1, isp], s).stroke(Stage.wire, style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
            Circle().fill(Stage.nodeBorder).frame(width: 9 * s, height: 9 * s).position(hub * s)
            Group {
                node("ana", 44).position(ana * s)
                node("bia", 44).position(bia * s)
                node("r1", 36).position(r1 * s)
                node("web", 68).position(web * s)
                node(lang.t("isp", "provedor"), 68).position(isp * s)
            }
            Group {
                Text("hub").fixedSize().position(CGPoint(x: 72, y: 60) * s)
                Text(latency("lan")).fixedSize().position(CGPoint(x: 96, y: 30) * s)
                Text(latency("wan")).fixedSize().position(CGPoint(x: 164, y: 16) * s)
                Text(latency("isp")).fixedSize().position(CGPoint(x: 164, y: 71) * s)
                Text("LAN \(subnet)").fixedSize().position(CGPoint(x: 51, y: 96) * s)
            }
            .font(Theme.scaled(10.5, scale: s, design: .monospaced))
            .foregroundStyle(Stage.address)
        }
        .frame(width: 262 * s, height: 106 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t(
            "ana, bia, and r1 on the LAN \(subnet), through a hub, \(latency("lan")). r1 to web, \(latency("wan")). r1 to the ISP, \(latency("isp")).",
            "ana, bia e r1 na LAN \(subnet), por um hub, \(latency("lan")). r1 até web, \(latency("wan")). r1 até o provedor, \(latency("isp"))."
        ))
    }

    private var subnet: String {
        lab.simulation?.topology.routes.first { $0.iface == 0 }.map { "\($0.prefix)/\($0.length)" } ?? ""
    }

    private func latency(_ link: String) -> String {
        lab.simulation?.topology.links.first { $0.name == link }.map { Numbers.ms($0.latency, language: lang) } ?? ""
    }

    private func wire(_ points: [CGPoint], _ s: CGFloat) -> Path {
        Path { $0.addLines(points.map { $0 * s }) }
    }

    private func node(_ name: String, _ width: CGFloat) -> some View {
        let s = min(scale, Self.maxScale)
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(name)
            .font(Theme.scaled(11.5, scale: s, weight: .semibold))
            .foregroundStyle(Stage.text)
            .frame(width: width * s, height: 24 * s)
            .background(Stage.node, in: shape)
            .overlay(shape.strokeBorder(Stage.nodeBorder))
    }
}

private func * (point: CGPoint, scale: CGFloat) -> CGPoint {
    CGPoint(x: point.x * scale, y: point.y * scale)
}

private struct StatusLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            item(.mine, lang.t("passes every test", "passa em todos os testes"))
            item(.mineEarlier, lang.t("your last version that passed; the code changed since", "a sua última versão que passou; o código mudou depois"))
            item(.building, lang.t("started; some tests still fail", "começada; algum teste ainda falha"))
            item(.reference, lang.t("the built-in piece, until you write your own", "a do curso, até você escrever a sua"))
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.secondary)
    }

    private func item(_ status: PieceStatus, _ text: String) -> some View {
        HStack(spacing: 6) {
            StatusBadge(status: status)
            Text(text)
        }
    }
}

/// Overview inspector: details for the piece selected on the stack map.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(NetworkLab.self) private var lab
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            if let checkpoint = app.book.checkpoint(id: app.mapPiece) {
                let saved = app.progress.progress(checkpoint.id)
                let status = app.status(checkpoint)
                VStack(alignment: .leading, spacing: 14) {
                    LabelText(app.t("Selected piece", "Peça selecionada"))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(checkpoint.title)
                            .font(Theme.panelTitle(scale).monospaced())
                            .foregroundStyle(Theme.text)
                        Text("Checkpoint \(checkpoint.number) · \(checkpoint.role ?? checkpoint.concept)")
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                        if checkpoint.pieces != [checkpoint.title] {
                            Text(app.t("You write ", "Você escreve ") + checkpoint.pieces.joined(separator: ", "))
                                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                    if let title = checkpoint.reading?.title {
                        Text(title)
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .foregroundStyle(Theme.text)
                    }
                    MarkdownText(text: firstParagraph(checkpoint), size: 13)
                    if let chapter = app.readings.first(where: { $0.id == checkpoint.chapter }) {
                        Button { app.route = .reading(chapter.id) } label: {
                            Label(app.t("Fundamentals: \(chapter.title)", "Fundamentos: \(chapter.title)"), systemImage: "book")
                        }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .help(app.t(
                            "Open the Fundamentals chapter that explains this piece",
                            "Abrir o capítulo dos Fundamentos que explica esta peça"
                        ))
                    }
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                        row(
                            app.t("Tests", "Testes"),
                            saved.total > 0
                                ? app.t("\(saved.passed) of \(saved.total)", "\(saved.passed) de \(saved.total)")
                                : app.t("not run yet", "ainda não rodou")
                        )
                        row(
                            app.t("Runs on", "Roda em"),
                            checkpoint.id == "router" ? "r1" : app.t("ana, bia, and web", "ana, bia e web")
                        )
                        row(
                            app.t("In network now", "Na rede agora"),
                            lab.isMine(checkpoint.pieces.last ?? "")
                                ? app.t("your piece", "a sua peça")
                                : app.t("reference", "a referência")
                        )
                        GridRow {
                            Text(app.t("Status", "Situação")).foregroundStyle(Theme.secondary)
                            StatusBadge(status: status)
                        }
                    }
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                    VStack(alignment: .leading, spacing: 8) {
                        Button { app.route = .checkpoint(checkpoint.id) } label: {
                            Label(
                                status == .reference
                                    ? app.t("Start this piece", "Começar esta peça")
                                    : app.t("Open checkpoint", "Abrir o checkpoint"),
                                systemImage: "chevron.left.forwardslash.chevron.right"
                            )
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            if status != .reference { lab.myPieces = true }
                            app.route = .network
                        } label: {
                            Label(app.t("View in Pocket Network", "Ver na rede de bolso"), systemImage: "point.3.connected.trianglepath.dotted")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .controlSize(.large)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func firstParagraph(_ checkpoint: Checkpoint) -> String {
        let text = checkpoint.reading?.text ?? checkpoint.summary
        return text.components(separatedBy: "\n\n").first ?? text
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value).fontWeight(.semibold)
        }
    }
}
