import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import TCPCore

/// The full path: one exchange of ana's computer, step by step, through every layer and the two rings the
/// driver shares with the card.
struct PathView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let lab = app.pathLab
        GeometryReader { geo in
            let width = min(geo.size.width, Theme.labMaxWidth) - 48
            let isWide = width >= 1000
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Full Path", "Caminho completo"),
                    subtitle: lab.scenario.summary(lang),
                    reserving: PathScenario.allCases.map { $0.summary(lang) },
                    stacksBelow: 900
                ) { PathControls(lab: lab) }
                if isWide {
                    notes(lab)
                    if lab.problem == nil {
                        PathNarration(lab: lab)
                        HStack(alignment: .top, spacing: 14) {
                            ScrollView { stage(lab) }.scrollBounceBehavior(.basedOnSize).frame(width: min(width * 0.46, 620))
                            VStack(spacing: 14) {
                                PathFrameCard(lab: lab).layoutPriority(1)
                                PathEvents(lab: lab)
                            }
                        }
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            notes(lab)
                            if lab.problem == nil {
                                PathNarration(lab: lab)
                                stage(lab)
                                PathFrameCard(lab: lab)
                                PathEvents(lab: lab).frame(height: 340)
                            }
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, isWide ? 16 : 0)
            .frame(maxWidth: Theme.labMaxWidth, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task(id: lab.key) { await lab.loadIfStale() }
        .onDisappear { lab.player.stop() }
    }

    @ViewBuilder private func notes(_ lab: PathLab) -> some View {
        if app.lab.myPieces { PiecesNote(mine: lab.passing) }
        if let problem = lab.problem, !lab.loading { ProblemBox(message: problem) }
        if let crash = lab.run?.crash { CrashBox(crash: crash) }
    }

    private func stage(_ lab: PathLab) -> some View {
        VStack(spacing: 0) {
            PathStage(lab: lab).padding(14)
            Divider().overlay(Stage.border)
            PlayerBar(player: lab.player, ready: !lab.loading && lab.run != nil)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
        }
        .stage()
    }
}

private struct PathControls: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked
    @Bindable var lab: PathLab

    var body: some View {
        Group {
            if stacked {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { scenarios; faults; pieces }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) { scenarios; faults }
                        pieces
                    }
                }
            } else {
                HStack(spacing: 8) { scenarios; faults; pieces }
            }
        }
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
    }

    private var scenarios: some View {
        Picker(lang.t("Scenario", "Cenário"), selection: $lab.scenario) {
            ForEach(PathScenario.allCases) { Text($0.title(lang)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }

    private var faults: some View {
        Menu {
            ForEach(PathFault.allCases) { fault in
                Toggle(isOn: Binding(get: { lab.faults.contains(fault) }, set: { on in
                    if on { lab.faults.insert(fault) } else { lab.faults.remove(fault) }
                })) {
                    Text(fault.title(lang))
                    Text(fault.summary(lang))
                }
            }
        } label: {
            Label(lab.faults.isEmpty ? lang.t("No faults", "Sem falhas") : lang.many(lab.faults.count, "fault", "faults", "falha", "falhas"),
                  systemImage: "bolt.trianglebadge.exclamationmark")
        }
        .fixedSize()
        .help(lang.t("What goes wrong with the card and the cable", "O que dá errado com a placa e o cabo"))
    }

    private var pieces: some View {
        Picker(lang.t("Pieces", "Peças"), selection: Bindable(app.lab).myPieces) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lang.t("Run the path with the reference pieces or with the ones you wrote",
                     "Rodar o caminho com as peças de referência ou com as que você escreveu"))
    }
}

extension PathRun.Layer {
    var tint: Color {
        switch self {
        case .app: LayerInk.application
        case .transport: LayerInk.tcp
        case .ip: LayerInk.ip
        case .link: LayerInk.ethernet
        case .driver: TokenPalette.op
        case .card: TokenPalette.number
        case .cable, .outside: Theme.secondary
        }
    }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .app: lang.t("Application", "Aplicação")
        case .transport: lang.t("Transport", "Transporte")
        case .ip: "IP"
        case .link: "Ethernet"
        case .driver: "Driver"
        case .card: lang.t("Card", "Placa")
        case .cable: lang.t("Cable", "Cabo")
        case .outside: lang.t("The other side", "O outro lado")
        }
    }
}

/// What the current step does, in the words of the run, with the outcome on the last one.
private struct PathNarration: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: PathLab

    var body: some View {
        let event = lab.loading ? nil : lab.event
        let tint = event.map { $0.bad ? Theme.fail : $0.layer.tint } ?? Theme.secondary
        HStack(spacing: 12) {
            Circle()
                .strokeBorder(tint, lineWidth: 1.5)
                .overlay(Circle().fill(tint).padding(6))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(event.map { $0.layer.title(lang) + ": " + $0.title } ?? lang.t("Running…", "Rodando…"))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(detail(event))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(lab.player.atEnd && lab.run?.ok == false ? Theme.fail : Theme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(event.map { "t = " + PathRun.clock($0.t, lang) } ?? "")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .card()
        .accessibilityElement(children: .combine)
    }

    private func detail(_ event: PathRun.Event?) -> String {
        let outcome = lab.player.atEnd && event != nil ? lab.run.map { lang.t("Outcome: ", "Resultado: ") + $0.text } : nil
        return [event?.detail, outcome].compactMap { $0 }.joined(separator: " · ")
    }
}

/// The layers of ana's computer from the application down, with the rings between the driver and the card.
private struct PathStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    let lab: PathLab

    var body: some View {
        let event = lab.event
        VStack(alignment: .leading, spacing: 5) {
            LabelText(lang.t("ana's computer", "O computador de ana"), color: Stage.muted)
            ForEach([PathRun.Layer.app, .transport, .ip, .link, .driver], id: \.self) { row($0, event) }
            memory(event)
            ForEach([PathRun.Layer.card, .cable], id: \.self) { row($0, event) }
            LabelText(lang.t("Past the cable", "Depois do cabo"), color: Stage.muted).padding(.top, 4)
            row(.outside, event)
        }
        .animation(still ? nil : .smooth(duration: 0.2), value: lab.player.step)
        .opacity(lab.loading ? 0.5 : 1)
    }

    private func row(_ layer: PathRun.Layer, _ event: PathRun.Event?) -> some View {
        let here = event?.layer == layer, tint = event?.bad == true ? Theme.fail : layer.tint
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return HStack(spacing: 10) {
            Text(layer.title(lang))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.3, weight: .semibold))
                .foregroundStyle(here ? Stage.text : Stage.address)
                .fixedSize()
            Spacer(minLength: 0)
            if here, let event {
                Text(event.title)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Stage.text)
                    .lineLimit(1)
                if let way = event.way {
                    Image(systemName: way == .down ? "arrow.down" : "arrow.up")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .bold))
                        .foregroundStyle(tint)
                        .accessibilityLabel(way == .down ? lang.t("going down", "descendo") : lang.t("going up", "subindo"))
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 30 * min(max(scale, 1), 1.3))
        .background(here ? tint.opacity(0.26) : Stage.node.opacity(0.7), in: shape)
        .overlay(shape.strokeBorder(here ? tint : Stage.nodeBorder.opacity(0.5), lineWidth: here ? 2 : 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(here ? .isSelected : [])
    }

    private func memory(_ event: PathRun.Event?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(lang.t("Memory both can touch", "Memória que os dois alcançam")).foregroundStyle(Stage.muted)
                Spacer(minLength: 4)
                let on = event?.interrupts ?? true
                Label(on ? lang.t("interrupts on", "interrupções ligadas") : lang.t("interrupts off", "interrupções desligadas"),
                      systemImage: on ? "bell.fill" : "bell.slash.fill")
                    .foregroundStyle(on ? Stage.address : TokenPalette.number)
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.3))
            ring(lang.t("To send", "Para enviar"), event?.send ?? [], waiting: event?.backlog ?? 0)
            ring(lang.t("To receive", "Para receber"), event?.receive ?? [], waiting: 0)
            FlowLayout(spacing: 12) {
                key(lang.t("the driver's", "do driver"), nil)
                key(lang.t("the card's", "da placa"), RingInk.card)
                key(lang.t("returned", "devolvida"), RingInk.done)
            }
            .accessibilityHidden(true)
        }
        .padding(12)
        .background(Stage.node.opacity(0.35), in: shape)
        .overlay(shape.strokeBorder(Stage.nodeBorder.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .padding(.horizontal, 10)
    }

    private func ring(_ name: String, _ slots: [PathRun.Slot], waiting: Int) -> some View {
        HStack(spacing: 6) {
            Text(name)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .medium))
                .foregroundStyle(Stage.address)
                .frame(width: 84 * min(max(scale, 1), 1.3), alignment: .leading)
            ForEach(slots.indices, id: \.self) { slot(slots[$0], $0, of: name) }
            if waiting > 0 {
                Text("+\(waiting)")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold).monospacedDigit())
                    .foregroundStyle(TokenPalette.number)
                    .help(lang.t("Frames waiting for a slot", "Quadros esperando uma vaga"))
                    .accessibilityLabel(lang.many(waiting, "frame waiting for a slot", "frames waiting for a slot", "quadro esperando uma vaga", "quadros esperando uma vaga"))
            }
            Spacer(minLength: 0)
        }
    }

    private func slot(_ slot: PathRun.Slot, _ index: Int, of ring: String) -> some View {
        let tint: Color? = switch slot.state {
        case .empty: nil
        case .card: RingInk.card
        case .done: RingInk.done
        }
        let state = switch slot.state {
        case .empty: lang.t("the driver's", "do driver")
        case .card: lang.t("the card's", "da placa")
        case .done: lang.t("returned", "devolvida")
        }
        let size = min(max(scale, 1), 1.15)
        return Button { lab.pickedFrame = slot.frame } label: {
            Text(slot.frame.map { "\($0 + 1)" } ?? " ")
                .font(Theme.scaled(11, scale: size, weight: .bold).monospacedDigit())
                .foregroundStyle(Stage.text)
                .frame(maxWidth: 30 * size)
                .frame(height: 24 * size)
                .background { Swatch(tint: tint ?? Stage.muted, hollow: tint == nil, radius: Theme.chipRadius) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(slot.frame != nil)
        .accessibilityLabel("\(ring), " + lang.t("slot \(index)", "vaga \(index)") + ": \(state)" + (slot.frame.map { lang.t(", frame \($0 + 1)", ", quadro \($0 + 1)") } ?? ""))
    }

    private func key(_ text: String, _ tint: Color?) -> some View {
        HStack(spacing: 5) {
            Swatch(tint: tint ?? Stage.muted, hollow: tint == nil).frame(width: 10, height: 10)
            Text(text).font(Theme.scaled(11, scale: scale, maxFactor: 1.3)).foregroundStyle(Stage.muted)
        }
    }
}

/// The bytes of the frame of the step, by field.
private struct PathFrameCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lab: PathLab

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(lab.frame.map { lang.t("Frame \($0 + 1)", "Quadro \($0 + 1)") } ?? lang.t("Frame", "Quadro"))
                Spacer()
                if lab.pickedFrame != nil {
                    Button(lang.t("Back to step", "Voltar ao passo")) { lab.pickedFrame = nil }.figureControls()
                } else if let frame = lab.decoded {
                    Text(lang.many(frame.bytes.count, "byte", "bytes", "byte", "bytes")).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.secondary)
                }
            }
            if let frame = lab.decoded {
                Text(frame.summary)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                FrameBytesView(frame: frame, chosen: Bindable(lab).chosenByte, limit: 112)
                FigureLegend(entries: frame.legend(lang))
                FigureNote(frame.story(at: lab.chosenByte, lang), color: Theme.text)
            } else {
                Text(lang.t("No frame yet: the application has not asked for anything.", "Nenhum quadro ainda: a aplicação não pediu nada."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct PathEvents: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    let lab: PathLab

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                LabelText(lang.t("Events", "Eventos"))
                Spacer()
                if let run = lab.run {
                    Text(lang.many(run.events.count, "event", "events", "evento", "eventos") + " · "
                        + lang.many(run.counters.interrupts, "interrupt", "interrupts", "interrupção", "interrupções"))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            ScrollViewReader { proxy in
                List {
                    if let events = lab.run?.events {
                        ForEach(events.indices, id: \.self) { i in
                            row(events[i])
                                .contentShape(.rect)
                                .onTapGesture { lab.player.go(i) }
                                .listRowBackground(
                                    RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                                        .fill(i == lab.player.step ? Theme.selection : .clear)
                                        .padding(.horizontal, 6)
                                )
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(i == lab.player.step ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .disabled(lab.loading)
                .onKeyPress(.upArrow) { lab.player.go(lab.player.step - 1); return .handled }
                .onKeyPress(.downArrow) { lab.player.go(lab.player.step + 1); return .handled }
                .task(id: lab.run) { proxy.scrollTo(lab.player.step, anchor: .center) }
                .onChange(of: lab.player.step) { _, step in
                    withAnimation(still ? nil : .easeInOut(duration: 0.25)) { proxy.scrollTo(step, anchor: lab.player.playing ? .center : nil) }
                }
            }
            .frame(minHeight: 100)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .card(fill: Theme.panelRaised.opacity(0.7))
    }

    private func row(_ event: PathRun.Event) -> some View {
        let grow = min(max(scale, 1), 1.3), tint = event.bad ? Theme.fail : event.layer.tint
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(PathRun.clock(event.t, lang))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .frame(width: 72 * grow, alignment: .trailing)
            Text(event.layer.title(lang))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 84 * grow, alignment: .leading)
            Text(event.title)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                .foregroundStyle(event.bad ? Theme.fail : Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let frame = event.frame {
                Text("\(frame + 1)")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .accessibilityLabel(lang.t("frame \(frame + 1)", "quadro \(frame + 1)"))
            }
        }
        .padding(.vertical, 2)
    }
}

/// The inspector of the full path: the counters of the card, and every field of the frame.
struct PathInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let lab = app.pathLab
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let counters = lab.run?.counters {
                    FieldGroup(title: lang.t("The card, in the whole run", "A placa, na execução inteira"), rows: [
                        (lang.t("interrupts", "interrupções"), "\(counters.interrupts)"),
                        (lang.t("turns", "turnos"), "\(counters.polls)"),
                        (lang.t("lost, no buffer", "perdidos, sem buffer"), "\(counters.dropped)"),
                        (lang.t("refused on arrival", "recusados na chegada"), "\(counters.refused)"),
                    ])
                }
                if let frame = lab.decoded {
                    ForEach(frame.layers) { layer in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Circle().fill(layer.kind.tint).frame(width: 8, height: 8).accessibilityHidden(true)
                                LabelText(layer.title(lang))
                                Spacer()
                                Text(lang.many(layer.bytes.count, "byte", "bytes", "byte", "bytes")).font(.caption.monospacedDigit()).foregroundStyle(Theme.secondary)
                            }
                            ForEach(layer.fields) { row($0, lab) }
                        }
                    }
                } else {
                    Text(lang.t("The fields of the frame show up here.", "Os campos do quadro aparecem aqui."))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func row(_ field: DecodedField, _ lab: PathLab) -> some View {
        let lit = lab.chosenByte == field.id
        return Button { lab.chosenByte = field.id } label: {
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(field.name)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.secondary)
                    Spacer(minLength: 4)
                    Text(field.value)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, design: .monospaced))
                        .foregroundStyle(field.isBad ? Theme.fail : Theme.text)
                        .multilineTextAlignment(.trailing)
                }
                if let note = field.note {
                    Text(note)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(field.isBad ? Theme.fail : Theme.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(lit ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}
