import LearnCore
import LearnUI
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
                    stacksBelow: 700
                ) { LabControls() }
                if lab.myPieces { PiecesNote() }
                if let problem = lab.problem, !lab.loading {
                    ProblemBox(message: problem)
                } else {
                    Narration()
                    VStack(spacing: 0) {
                        TopologyView()
                            .frame(height: min(max(geo.size.height - 460, 185), 320))
                        Divider().overlay(Stage.border)
                        PlayerBar()
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                    }
                    .stage()
                    EventList()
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
                        scenarioPicker
                        piecesPicker
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        scenarioPicker
                        piecesPicker
                    }
                }
            } else {
                VStack(alignment: .trailing, spacing: 8) {
                    scenarioPicker
                    piecesPicker
                }
            }
        }
        .controlSize(stacked ? .small : .regular)
    }

    private var scenarioPicker: some View {
        Picker(lang.t("Scenario", "Cenário"), selection: Binding(get: { lab.scenario }, set: { lab.choose($0) })) {
            ForEach(NetworkLab.Scenario.lessons) { Text(lab.title(of: $0)).tag($0) }
            if lab.scenario.isExtra {
                Text(lab.title(of: lab.scenario)).tag(lab.scenario)
            }
        }
        .pickerStyle(.segmented)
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
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let mine = lab.started
        HStack(spacing: 8) {
            Image(systemName: "person.crop.circle").foregroundStyle(Theme.link).accessibilityHidden(true)
            if mine.isEmpty {
                Text(lang.t(
                    "You haven't written any piece yet: the whole network runs on the reference stack.",
                    "Você ainda não escreveu nenhuma peça: a rede roda toda com a referência."
                ))
            } else {
                let names = Text(mine.flatMap(\.pieces).joined(separator: ", "))
                    .font(.callout.monospaced())
                    .foregroundStyle(Theme.text)
                if lang == .pt {
                    Text("Suas: \(names). O resto é a referência.").foregroundStyle(Theme.secondary)
                } else {
                    Text("Yours: \(names). The rest uses the reference stack.").foregroundStyle(Theme.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .font(.callout)
        .lineLimit(1)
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
                    .lineLimit(2)
                if !detail.isEmpty {
                    Text(detail)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(2)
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
    @Environment(NetworkLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        @Bindable var lab = lab
        HStack(spacing: 12) {
            ActionBar(spacing: 6) {
                Button { lab.go(0) } label: { Label(lang.t("Jump to start", "Voltar ao início"), systemImage: "backward.end.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Jump to start (⌥⌘←)", "Voltar ao início (⌥⌘←)"))
                    .accessibilityLabel(lang.t("Jump to start", "Voltar ao início"))
                    .disabled(lab.step == 0)
                Button { lab.go(lab.step - 1) } label: { Label(lang.t("Previous step", "Passo anterior"), systemImage: "backward.frame.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Previous step (⌘←)", "Passo anterior (⌘←)"))
                    .accessibilityLabel(lang.t("Previous step", "Passo anterior"))
                    .disabled(lab.step == 0)
                Button { lab.togglePlay() } label: {
                    Label(
                        lab.playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"),
                        systemImage: lab.playing ? "pause.fill" : "play.fill"
                    )
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .help(lab.playing ? lang.t("Pause (⌘↩)", "Pausar (⌘↩)") : lang.t("Play (⌘↩)", "Reproduzir (⌘↩)"))
                .accessibilityLabel(lab.playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
                Button { lab.go(lab.step + 1) } label: { Label(lang.t("Next step", "Próximo passo"), systemImage: "forward.frame.fill") }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .help(lang.t("Next step (⌘→)", "Próximo passo (⌘→)"))
                    .accessibilityLabel(lang.t("Next step", "Próximo passo"))
                    .disabled(lab.atEnd)
                Menu {
                    Picker(lang.t("Speed", "Velocidade"), selection: $lab.speed) {
                        ForEach(NetworkLab.Speed.allCases) { Text($0.label(language: lang)).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    HStack(spacing: 4) {
                        Text(lab.speed.label(language: lang))
                            .font(.callout.weight(.medium).monospacedDigit())
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2.weight(.semibold))
                    }
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(lang.t("Playback speed", "Velocidade da reprodução"))
                .accessibilityLabel(lang.t("Playback speed", "Velocidade da reprodução"))
            }
            Text(lab.ready
                 ? lang.t("step \(lab.step + 1) of \(lab.stepCount)", "passo \(lab.step + 1) de \(lab.stepCount)")
                 : lang.t("loading…", "carregando…"))
                .font(.callout.monospacedDigit())
                .foregroundStyle(Stage.address)
                .fixedSize()
        }
        .controlSize(.large)
        .disabled(!lab.ready)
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
            let name = frame.kindName(language: language)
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
                            EventRow(event: sim.events[i], simulation: sim)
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
                .task(id: lab.simulation == nil) { proxy.scrollTo(lab.step, anchor: .center) }
                .onChange(of: lab.step) { _, step in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                        proxy.scrollTo(step, anchor: lab.playing ? .center : nil)
                    }
                }
            }
            .frame(minHeight: 100)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .card(fill: Theme.panelRaised.opacity(0.7))
    }
}

private struct EventRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let event: NetEvent
    let simulation: Simulation

    var body: some View {
        let text = simulation.text(for: event, language: lang)
        let tag = EventTag(event: event, simulation: simulation, language: lang)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Numbers.ms(event.t, language: lang))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .frame(width: 54, alignment: .trailing)
            Text(text.route)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .frame(width: 108, alignment: .leading)
            Text(tag.text)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .bold, design: .monospaced))
                .foregroundStyle(tag.color)
                .lineLimit(1)
                .frame(width: 66, alignment: .leading)
            Text(text.title)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                .foregroundStyle(event.ignored == true ? Theme.secondary : Theme.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .help(text.title)
            Spacer(minLength: 0)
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
