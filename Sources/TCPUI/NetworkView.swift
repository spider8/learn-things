import AppKit
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import TCPCore

/// Pocket Network: step through a scenario on the reference stack or with your own pieces.
struct NetworkView: View {
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Pocket Network", "Rede de bolso"),
                    subtitle: lab.summary(of: lab.scenario),
                    reserving: NetworkLab.Scenario.lessons.map(lab.summary),
                    stacksBelow: 700
                ) { LabControls() }
                if lab.myPieces { PiecesNote(mine: lab.passing) }
                if let problem = lab.problem, !lab.loading {
                    ProblemBox(message: problem)
                } else {
                    Narration()
                    let width = min(geo.size.width, Theme.labMaxWidth) - 48
                    if width >= 1200 {
                        HStack(spacing: 14) {
                            stage { TopologyView() }
                            EventList().frame(width: min(width * 0.38, 640))
                        }
                    } else {
                        stage { TopologyView().frame(height: Self.stageHeight(in: geo.size.height)) }
                        EventList()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: Theme.labMaxWidth, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task(id: lab.scenario) { await lab.loadIfStale() }
    }

    /// With the events below, the stage has what the header and nine rows leave; in a tall window,
    /// just over half of what the header leaves.
    private static func stageHeight(in height: CGFloat) -> CGFloat {
        max(min(max(height - 460, 185), 320), (height - 265) * 0.55)
    }

    private func stage(@ViewBuilder topology: () -> some View) -> some View {
        VStack(spacing: 0) {
            topology()
            Divider().overlay(Stage.border)
            PlayerBar(player: lab.player, ready: lab.ready)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
        }
        .stage()
    }
}

/// Scenario picker and piece source toggle: shared by Pocket Network and Sender views.
struct LabControls: View {
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        Group {
            if stacked {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        scenarioPicker.pickerStyle(.segmented)
                        piecesPicker
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        scenarioPicker.pickerStyle(.segmented)
                        piecesPicker
                    }
                    HStack(spacing: 8) {
                        scenarioPicker.pickerStyle(.menu)
                        piecesPicker
                    }
                }
            } else {
                VStack(alignment: .trailing, spacing: 8) {
                    scenarioPicker.pickerStyle(.segmented)
                    piecesPicker
                }
            }
        }
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
    }

    private var scenarioPicker: some View {
        Picker(lang.t("Scenario", "Cenário"), selection: Binding(get: { lab.scenario }, set: { lab.choose($0) })) {
            ForEach(NetworkLab.Scenario.lessons) { Text(lab.title(of: $0)).tag($0) }
            if lab.scenario.isExtra {
                Text(lab.title(of: lab.scenario)).tag(lab.scenario)
            }
        }
        .labelsHidden()
        .fixedSize()
    }

    private var piecesPicker: some View {
        @Bindable var lab = lab
        return Picker(lang.t("Pieces", "Peças"), selection: $lab.myPieces) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lang.t(
            "Run the network with the reference pieces or with the ones you wrote",
            "Rodar a rede com as peças de referência ou com as que você escreveu"
        ))
    }
}

/// Lists which student pieces are active in the current run.
struct PiecesNote: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.appLanguage) private var lang
    let mine: [Checkpoint]

    /// The Overview's counts, one per part: without them the total here didn't match the one there.
    private var split: String {
        Part.allCases.compactMap { part in
            let count = app.ownership(of: app.book(part).checkpoints).elsewhere
            return count == 0 ? nil : "\(count) " + part.belonging(count, lang)
        }.joined(separator: ", ")
    }

    /// Every piece by name, or the name of the part when all of it is the student's: the whole course does
    /// not fit in the note.
    private var ownNames: [String] {
        Part.allCases.flatMap { part in
            let own = mine.filter { $0.part == part.rawValue }
            let whole = own.count > 1 && own.count == app.book(part).checkpoints.count
            return whole ? [part.shortTitle(lang)] : own.flatMap(\.pieces)
        }
    }

    var body: some View {
        let elsewhere = app.ownership(of: app.allCheckpoints).elsewhere
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "person.crop.circle").foregroundStyle(Theme.link).accessibilityHidden(true)
            if mine.isEmpty {
                Text(LabPieces.note(mine: [], of: app.allCheckpoints.count, elsewhere: elsewhere, split: split, lab: lang.t("the network", "a rede"), lang))
            } else {
                let names = Text(ownNames.joined(separator: ", "))
                    .font(.callout.monospaced())
                    .foregroundStyle(Theme.text)
                let more = elsewhere == 0 ? "" : lang.t(" \(elsewhere) more saved in Portuguese.", " Mais \(elsewhere) em inglês.")
                if lang == .pt {
                    Text("Suas: \(names). O resto é a referência.\(more)").foregroundStyle(Theme.secondary)
                } else {
                    Text("Yours: \(names). The rest uses the reference stack.\(more)").foregroundStyle(Theme.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .font(.callout)
        .lineLimit(4)
    }
}

/// Current step narration: title line, detail line, and virtual clock.
struct Narration: View {
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let text = lab.loading ? nil : lab.eventText
        let detail = text?.detail.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        HStack(alignment: .center, spacing: 12) {
            Circle()
                .strokeBorder(color, lineWidth: 1.5)
                .overlay(Circle().fill(color).padding(6))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(lab.loading ? lang.t("Running simulation…", "Rodando a simulação…") : text?.title ?? "")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(scale > 1.2 ? nil : 2)
                if !detail.isEmpty {
                    Text(detail)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(scale > 1.2 ? nil : 2)
                }
            }
            Spacer(minLength: 8)
            Text("t = " + Numbers.ms(lab.clock, language: lang))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .accessibilityLabel(lang.t("time ", "tempo ") + Numbers.ms(lab.clock, language: lang))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .card()
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        guard !lab.loading, let event = lab.event else { return Theme.secondary }
        return EventTag(event: event, simulation: lab.simulation, language: lang).color
    }
}

/// Transport controls in Liquid Glass in the stage footer.
struct PlayerBar: View {
    @Environment(\.appLanguage) private var lang
    @Bindable var player: StepPlayer
    let ready: Bool

    var body: some View {
        HStack(spacing: 12) {
            ActionBar(spacing: 6) {
                Button { player.go(0) } label: { Label(lang.t("Jump to start", "Voltar ao início"), systemImage: "backward.end.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Jump to start (⌥⌘←)", "Voltar ao início (⌥⌘←)"))
                    .accessibilityLabel(lang.t("Jump to start", "Voltar ao início"))
                    .disabled(player.step == 0)
                Button { player.go(player.step - 1) } label: { Label(lang.t("Previous step", "Passo anterior"), systemImage: "backward.frame.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Previous step (⌘←)", "Passo anterior (⌘←)"))
                    .accessibilityLabel(lang.t("Previous step", "Passo anterior"))
                    .disabled(player.step == 0)
                Button { player.toggle() } label: {
                    Label(
                        player.playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"),
                        systemImage: player.playing ? "pause.fill" : "play.fill"
                    )
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .help(player.playing ? lang.t("Pause (⌘↩)", "Pausar (⌘↩)") : lang.t("Play (⌘↩)", "Reproduzir (⌘↩)"))
                .accessibilityLabel(player.playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
                Button { player.go(player.step + 1) } label: { Label(lang.t("Next step", "Próximo passo"), systemImage: "forward.frame.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Next step (⌘→)", "Próximo passo (⌘→)"))
                    .accessibilityLabel(lang.t("Next step", "Próximo passo"))
                    .disabled(player.atEnd)
                Menu {
                    Picker(lang.t("Speed", "Velocidade"), selection: $player.speed) {
                        ForEach(StepPlayer.Speed.allCases) { Text($0.label(language: lang)).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Text(player.speed.label(language: lang))
                        .font(.callout.weight(.medium).monospacedDigit())
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .fixedSize()
                .help(lang.t("Playback speed", "Velocidade da reprodução"))
                .accessibilityLabel(lang.t("Playback speed", "Velocidade da reprodução"))
            }
            Text(ready
                 ? lang.t("step \(player.step + 1) of \(player.count)", "passo \(player.step + 1) de \(player.count)")
                 : lang.t("loading…", "carregando…"))
                .font(.callout.monospacedDigit())
                .foregroundStyle(Stage.address)
                .fixedSize()
        }
        .controlSize(.large)
        .disabled(!ready)
    }
}

/// Short tag and color for an event in the event list.
struct EventTag {
    let text: String
    let color: Color

    init(event: NetEvent, simulation: Simulation?, language: AppLanguage = .en) {
        switch event.kind {
        case .app:
            (text, color) = ("app", Theme.secondary)
        case .crash:
            (text, color) = (language.t("error", "erro"), Theme.fail)
        case .drop:
            (text, color) = (language.t("lost", "perdido"), SegmentPalette.lost)
        case .send, .arrive:
            guard let frame = event.frame.flatMap({ simulation?.frames[$0] }) else {
                (text, color) = ("?", Theme.secondary)
                return
            }
            let name = frame.kindName
            text = frame.tcp?.retransmit == true ? name + " ↻" : name
            color = SegmentPalette.color(for: frame)
        }
    }
}

/// Full list of simulation events synchronized with the current step.
private struct EventList: View {
    @Environment(NetworkLab.self) private var lab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var columns = EventColumns()
    @State private var width: CGFloat = 0

    private struct Fit: Equatable { let columns: EventColumns, width: CGFloat, scale: CGFloat }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                LabelText(lang.t("Events", "Eventos"))
                Spacer()
                if let sim = lab.simulation {
                    Text(lang.t(
                        "\(Numbers.integer(sim.events.count, language: lang)) events · \(Numbers.ms(sim.endedAt, language: lang))",
                        "\(Numbers.integer(sim.events.count, language: lang)) eventos · \(Numbers.ms(sim.endedAt, language: lang))"
                    ))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            ScrollViewReader { proxy in
                List {
                    if let sim = lab.simulation {
                        ForEach(sim.events.indices, id: \.self) { i in
                            EventRow(event: sim.events[i], simulation: sim, columns: columns.fitted(to: width, scale: scale))
                                .contentShape(Rectangle())
                                .onTapGesture { lab.go(i) }
                                .listRowBackground(
                                    RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                                        .fill(i == lab.step ? Theme.selection : .clear)
                                        .padding(.horizontal, 6)
                                )
                                .accessibilityAddTraits(i == lab.step ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .disabled(lab.loading)
                .onKeyPress(.upArrow) { lab.go(lab.step - 1); return .handled }
                .onKeyPress(.downArrow) { lab.go(lab.step + 1); return .handled }
                .task(id: lab.runs) { proxy.scrollTo(lab.step, anchor: .center) }
                // With another font size or width, each row has another height, and the current
                // step went out of view.
                .onChange(of: Fit(columns: columns, width: width, scale: scale)) {
                    Task { proxy.scrollTo(lab.step, anchor: .center) }
                }
                .onChange(of: lab.step) { _, step in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                        proxy.scrollTo(step, anchor: lab.playing ? .center : nil)
                    }
                }
            }
            .frame(minHeight: 100)
        }
        .onChange(of: EventColumns.Source(simulation: lab.simulation, language: lang, scale: scale), initial: true) { _, source in
            if let simulation = source.simulation {
                columns = EventColumns(simulation: simulation, language: lang, scale: scale)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .card(fill: Theme.panelRaised.opacity(0.7))
    }
}

/// The short columns are as wide as their longest text in this run, so none is cut.
private struct EventColumns: Equatable {
    /// What the widths depend on.
    struct Source: Equatable {
        let simulation: Simulation?
        let language: AppLanguage
        let scale: CGFloat
    }

    static let timeSize: CGFloat = 11.5, routeSize: CGFloat = 12, tagSize: CGFloat = 11

    var time: CGFloat = 54
    var route: CGFloat = 108
    var tag: CGFloat = 66
    /// In a narrow list the text moves below the short columns: beside them there was room for one
    /// word per line.
    var isStacked = false

    init() {}

    init(simulation: Simulation, language: AppLanguage, scale: CGFloat) {
        let grow = min(scale, 1.3)
        var routes = Set<String>(), tags = Set<String>()
        for event in simulation.events {
            routes.insert(simulation.text(for: event, language: language).route)
            tags.insert(EventTag(event: event, simulation: simulation, language: language).text)
        }
        func widest(_ texts: Set<String>, _ font: NSFont) -> CGFloat {
            texts.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max()?.rounded(.up) ?? 0
        }
        time = widest([Numbers.ms(simulation.endedAt, language: language)], .monospacedSystemFont(ofSize: Self.timeSize * grow, weight: .regular)) + 2
        route = widest(routes, .systemFont(ofSize: Self.routeSize * grow)) + 4
        tag = widest(tags, .monospacedSystemFont(ofSize: Self.tagSize * grow, weight: .bold)) + 4
    }
}

private extension EventColumns {
    /// The columns for a list this wide: a long route wraps, and a title left with too little room moves below.
    func fitted(to width: CGFloat, scale: CGFloat) -> EventColumns {
        var columns = self
        columns.route = min(route, max(width * 0.24, 100))
        columns.isStacked = width - 62 - time - columns.route - tag < 230 * min(scale, 1.35)
        if columns.isStacked { columns.route = route }
        return columns
    }
}

private struct EventRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let event: NetEvent
    let simulation: Simulation
    let columns: EventColumns

    var body: some View {
        let text = simulation.text(for: event, language: lang)
        let tag = EventTag(event: event, simulation: simulation, language: lang)
        let title = Text(text.title)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
            .foregroundStyle(event.ignored == true ? Theme.secondary : Theme.text)
            .fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(Numbers.ms(event.t, language: lang))
                    .font(Theme.scaled(EventColumns.timeSize, scale: scale, maxFactor: 1.3, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
                    .frame(width: columns.time, alignment: .trailing)
                Text(text.route)
                    .font(Theme.scaled(EventColumns.routeSize, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Theme.secondary)
                    .frame(minWidth: columns.isStacked ? 0 : columns.route, maxWidth: columns.route, alignment: .leading)
                Text(tag.text)
                    .font(Theme.scaled(EventColumns.tagSize, scale: scale, maxFactor: 1.3, weight: .bold, design: .monospaced))
                    .foregroundStyle(tag.color)
                    .lineLimit(1)
                    .frame(width: columns.tag, alignment: .leading)
                if !columns.isStacked { title }
                Spacer(minLength: 0)
            }
            if columns.isStacked { title.padding(.leading, columns.time + 10) }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ProblemBox: View {
    @Environment(\.appLanguage) private var lang
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(lang.t("Simulation did not run", "A simulação não rodou"), systemImage: "exclamationmark.triangle.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.fail)
            Text(message).font(.callout).foregroundStyle(Theme.secondary).textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(fill: Theme.fail.opacity(0.1))
    }
}
