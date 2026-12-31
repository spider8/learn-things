import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Inside the channel: the slots, who blocks, closing and `select`.
enum ChannelFigures: String, FigureGroup {
    case channelBuffer = "channel-buffer"
    case channelClose = "channel-close"
    case selectReady = "select-ready"

    var body: some View {
        switch self {
        case .channelBuffer: ChannelBufferFigure()
        case .channelClose: ChannelCloseFigure()
        case .selectReady: SelectReadyFigure()
        }
    }
}

// MARK: The pipe

/// A channel's slots, with a mark on the next one out. With no slots, just the pipe the value goes through.
private struct ChannelPipe: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: ChannelSketch
    let balls: Namespace.ID

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                Text(verbatim: "c")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TokenPalette.type)
                if sketch.isClosed {
                    Label(lang.t("closed", "fechado"), systemImage: "lock.fill")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.warn)
                        .transition(.opacity)
                }
            }
            HStack(spacing: 6) {
                if sketch.capacity == 0 {
                    Text(lang.t("no slots", "nenhuma casa"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 92 * s, height: 42 * s)
                } else {
                    ForEach(sketch.slots.indices, id: \.self) { index in
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(TokenPalette.type.opacity(sketch.slots[index] == nil ? 0.35 : 0.8), style: StrokeStyle(lineWidth: 1.2, dash: sketch.slots[index] == nil ? [4, 3] : []))
                            if let value = sketch.slots[index] {
                                ValueBall(text: "\(value)").matchedGeometryEffect(id: value, in: balls)
                            }
                        }
                        .frame(width: 42 * s, height: 42 * s)
                        .overlay(alignment: .bottom) {
                            // The queue is circular: the next one out isn't always the first slot.
                            if sketch.count > 0, index == sketch.receiveIndex {
                                Image(systemName: "arrowtriangle.up.fill")
                                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4))
                                    .foregroundStyle(Theme.pass)
                                    .offset(y: 14 * s)
                                    .help(lang.t("next to leave", "a próxima a sair"))
                            }
                        }
                    }
                }
            }
            .padding(6)
            .tintedBox(TokenPalette.type, lit: sketch.count > 0, radius: 12)
            HStack(spacing: 4) {
                Image(systemName: "arrowtriangle.up.fill").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.pass)
                Text(lang.t("next to leave", "próxima a sair")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            }
            .opacity(sketch.count > 0 ? 1 : 0)
            .padding(.top, sketch.capacity == 0 ? 0 : 5)
            Text(verbatim: "len \(sketch.count) · cap \(sketch.capacity)")
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .contentTransition(.numericText())
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Channel with capacity \(sketch.capacity)", "Canal de capacidade \(sketch.capacity)") + (sketch.isClosed ? lang.t(", closed", ", fechado") : ""))
        .accessibilityValue(sketch.count == 0 ? lang.t("empty", "vazio") : lang.t("holds ", "guarda ") + sketch.slots.compactMap { $0.map(String.init) }.joined(separator: ", "))
    }
}

/// The sender, the channel and the receiver: side by side, or stacked in the narrow column.
private struct ChannelBench<Left: View, Right: View>: View {
    @Environment(\.textScale) private var scale
    let sketch: ChannelSketch
    let balls: Namespace.ID
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        let s = scale.figureScale
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                left.frame(width: 178 * s)
                FigureArrow()
                ChannelPipe(sketch: sketch, balls: balls)
                FigureArrow()
                right.frame(width: 178 * s)
            }
            VStack(spacing: 8) {
                left.frame(width: 230 * s)
                FigureArrow(symbol: "arrow.down")
                ChannelPipe(sketch: sketch, balls: balls)
                FigureArrow(symbol: "arrow.down")
                right.frame(width: 230 * s)
            }
        }
    }
}

/// The button for a line of code.
private struct CodeButton: View {
    @Environment(\.textScale) private var scale
    let code: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: code).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
        }
    }
}

// MARK: Send and receive

private struct ChannelBufferFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var balls
    @State private var capacity = 0
    @State private var alone = false
    @State private var sketch = ChannelSketch(capacity: 0)

    private var stopped: Bool { !sketch.canSend || !sketch.canReceive }
    private var deadlock: Bool { alone && stopped }

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("capacity", "capacidade")).fixedSize()
                    FigurePicker(label: lang.t("Capacity", "Capacidade"), selection: $capacity, options: (0...3).map { ($0, "\($0)") })
                }
                FigurePicker(label: lang.t("Who sends and receives", "Quem envia e recebe"), selection: $alone, options: [
                    (false, lang.t("two goroutines", "duas goroutines")), (true, lang.t("just main", "só a main")),
                ])
            }
            ChannelBench(sketch: sketch, balls: balls) {
                VStack(spacing: 6) {
                    GoroutineCard(name: alone ? "main" : lang.t("sender", "quem envia"), line: "c <- \(sketch.waitingSend ?? sketch.nextValue)",
                                  state: senderState, reserving: [waitsForReceiver, waitsForSlot])
                    ValueBall(text: "\(sketch.waitingSend ?? sketch.nextValue)", tint: sketch.waitingSend == nil ? Theme.tertiary : TokenPalette.number)
                        .matchedGeometryEffect(id: sketch.waitingSend ?? sketch.nextValue, in: balls)
                        .accessibilityHidden(true)
                }
            } right: {
                VStack(spacing: 6) {
                    GoroutineCard(name: alone ? "main" : lang.t("receiver", "quem recebe"), line: "v := <-c", state: receiverState, reserving: [waitsForValue])
                    HStack(spacing: 4) {
                        ForEach(Array(sketch.received.suffix(5)), id: \.self) { value in
                            ValueBall(text: "\(value)", tint: Theme.pass, side: 24).matchedGeometryEffect(id: value, in: balls)
                        }
                    }
                    .frame(height: 30 * scale.figureScale)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("received: ", "recebidos: ") + sketch.received.map(String.init).joined(separator: ", "))
                }
            }
            HStack(spacing: 10) {
                CodeButton(code: "c <- \(sketch.nextValue)") { act { $0.send() } }
                    .disabled(!sketch.canSend || deadlock)
                    .accessibilityLabel(lang.t("Send \(sketch.nextValue)", "Enviar \(sketch.nextValue)"))
                CodeButton(code: "<-c") { act { $0.receive() } }
                    .disabled(!sketch.canReceive || deadlock)
                    .accessibilityLabel(lang.t("Receive", "Receber"))
                Button { restart() } label: { Image(systemName: "arrow.counterclockwise") }
                    .help(lang.t("Start over", "Recomeçar"))
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
                    .disabled(sketch == ChannelSketch(capacity: capacity))
            }
            .figureControls()
            OutcomeNote(kind: deadlock ? .bad : stopped ? .wait : .plain, text: note, reserving: longest)
                .frame(maxWidth: 560)
        }
        .onChange(of: capacity) { restart() }
        .onChange(of: alone) { restart() }
    }

    private var waitsForReceiver: String { lang.t("waits for a receiver", "espera alguém receber") }
    private var waitsForSlot: String { lang.t("waits for a free slot", "espera uma vaga") }
    private var waitsForValue: String { lang.t("waits for a value", "espera um valor") }

    private var senderState: GoroutineState {
        guard sketch.canSend else {
            let why = capacity == 0 ? waitsForReceiver : waitsForSlot
            return alone ? .stuck(why) : .parked(why)
        }
        return deadlock ? .stuck(waitsForValue) : .running
    }

    private var receiverState: GoroutineState {
        guard sketch.canReceive else { return alone ? .stuck(waitsForValue) : .parked(waitsForValue) }
        return deadlock ? .stuck(capacity == 0 ? waitsForReceiver : waitsForSlot) : .running
    }

    private func act(_ change: (inout ChannelSketch) -> Void) {
        withAnimation(still ? nil : .smooth(duration: 0.45)) { change(&sketch) }
    }

    private func restart() {
        withAnimation(still ? nil : .smooth(duration: 0.3)) { sketch = ChannelSketch(capacity: capacity) }
    }

    private var note: String {
        let text = describe(sketch.last)
        guard deadlock else { return text }
        return text + " " + lang.t("There is nobody else to wake it: `all goroutines are asleep - deadlock!`", "Não há mais ninguém para acordá-la: `all goroutines are asleep - deadlock!`")
    }

    private var longest: [String] {
        [describe(.senderParked(10)) + " " + lang.t("There is nobody else to wake it: `all goroutines are asleep - deadlock!`", "Não há mais ninguém para acordá-la: `all goroutines are asleep - deadlock!`"),
         describe(.receivedAndRefilled(10, stored: 11)), describe(.handed(10))]
    }

    private func describe(_ event: ChannelSketch.Event) -> String {
        switch event {
        case .stored(let value):
            lang.t("\(value) fit in a slot, and the sender moves on without waiting.", "O \(value) coube numa casa, e quem enviou segue sem esperar.")
        case .handed(let value):
            lang.t("The two sides met: \(value) went straight from one to the other, with no slot in between.", "Os dois lados se encontraram: o \(value) passou direto de um para o outro, sem casa no meio.")
        case .senderParked(let value):
            capacity == 0
                ? lang.t("There are no slots: the sender stops with \(value) in hand until someone receives.", "Não há casa nenhuma: quem envia para com o \(value) na mão até alguém receber.")
                : lang.t("Every slot is taken: the sender stops with \(value) in hand until one is free.", "Todas as casas estão ocupadas: quem envia para com o \(value) na mão até abrir uma vaga.")
        case .receiverParked:
            lang.t("There is no value: the receiver stops until one arrives.", "Não há valor nenhum: quem recebe para até chegar um.")
        case .received(let value):
            lang.t("\(value) left its slot. The receiver always gets the oldest value.", "O \(value) saiu da casa dele. Quem recebe pega sempre o mais antigo.")
        case .receivedAndRefilled(let value, let stored):
            lang.t("\(value) left, \(stored) took the free slot, and the waiting sender woke up.", "O \(value) saiu, o \(stored) ficou com a vaga, e quem esperava para enviar acordou.")
        default:
            lang.t("Send and receive in any order, and watch who has to stop.", "Envie e receba na ordem que quiser, e veja quem precisa parar.")
        }
    }
}

// MARK: Close

private struct ChannelCloseFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var balls
    @State private var sketch = Self.start
    @State private var reads: [String] = []
    @State private var looping = false
    @State private var loopEnded = false

    private static let start = ChannelSketch(capacity: 3, filled: 3)

    var body: some View {
        VStack(spacing: 16) {
            ChannelBench(sketch: sketch, balls: balls) {
                VStack(spacing: 6) {
                    GoroutineCard(name: lang.t("sender", "quem envia"), line: "c <- \(sketch.waitingSend ?? sketch.nextValue)",
                                  state: sketch.waitingSend == nil ? .running : .parked(lang.t("waits for a free slot", "espera uma vaga")),
                                  reserving: [lang.t("waits for a free slot", "espera uma vaga")])
                    ZStack {
                        if let value = sketch.waitingSend { ValueBall(text: "\(value)").matchedGeometryEffect(id: value, in: balls) }
                    }
                    .frame(height: 30 * scale.figureScale)
                }
            } right: {
                VStack(spacing: 6) {
                    GoroutineCard(name: lang.t("receiver", "quem recebe"), line: looping || loopEnded ? "for v := range c" : "v, ok := <-c", state: receiver,
                                  reserving: [lang.t("waits for a value", "espera um valor")])
                    HStack(spacing: 4) {
                        ForEach(Array(sketch.received.suffix(5)), id: \.self) { value in
                            ValueBall(text: "\(value)", tint: Theme.pass, side: 24).matchedGeometryEffect(id: value, in: balls)
                        }
                    }
                    .frame(height: 30 * scale.figureScale)
                }
            }
            FlowLayout(spacing: 8) {
                CodeButton(code: "v, ok := <-c") { act { $0.receive() } }.disabled(!sketch.canReceive || looping)
                CodeButton(code: "for v := range c") { looping = true; loopEnded = false }.disabled(!sketch.canReceive || looping)
                CodeButton(code: "close(c)") { act { $0.close() } }
                CodeButton(code: "c <- \(sketch.nextValue)") { act { $0.send() } }.disabled(!sketch.canSend)
                Button { restart() } label: { Image(systemName: "arrow.counterclockwise") }
                    .help(lang.t("Start over", "Recomeçar"))
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            .figureControls()
            HStack(spacing: 6) {
                Text(verbatim: "v, ok")
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                ForEach(Array(reads.suffix(5).enumerated()), id: \.offset) { _, read in
                    let real = read.hasSuffix("true")
                    Text(verbatim: read)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                        .foregroundStyle(real ? Theme.pass : Theme.warn)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .tintedBox(real ? Theme.pass : Theme.warn, radius: 4)
                        .fixedSize()
                }
                if reads.isEmpty { FigureNote(lang.t("nothing read yet", "nada lido ainda")).fixedSize() }
            }
            .frame(height: 24 * scale.figureScale)
            OutcomeNote(kind: kind, text: note(sketch.last), reserving: [note(.panicSendOnClosed), note(.drained), note(.closed), note(.panicInWaitingSend), loopNote])
                .frame(maxWidth: 560)
        }
        .task(id: looping) {
            // The loop receives on its own until the channel is closed and drained; open and empty, it waits.
            while looping, !Task.isCancelled {
                guard sketch.canReceive else { try? await Task.sleep(for: .milliseconds(150)); continue }
                if sketch.isClosed, sketch.count == 0 {
                    looping = false
                    loopEnded = true
                    return
                }
                act { $0.receive() }
                try? await Task.sleep(for: .milliseconds(650))
            }
        }
    }

    private var receiver: GoroutineState {
        if loopEnded { return .done }
        return sketch.canReceive ? .running : .parked(lang.t("waits for a value", "espera um valor"))
    }

    private func act(_ change: (inout ChannelSketch) -> Void) {
        withAnimation(still ? nil : .smooth(duration: 0.45)) {
            change(&sketch)
            if !looping { loopEnded = false }
            switch sketch.last {
            case .received(let value), .handed(let value), .receivedAndRefilled(let value, _): reads.append("\(value) true")
            case .drained where !looping: reads.append("0 false")
            case .closedWakingReceiver where !looping: reads.append("0 false")
            default: break
            }
        }
    }

    private func restart() {
        looping = false
        withAnimation(still ? nil : .smooth(duration: 0.3)) {
            sketch = Self.start
            reads = []
            loopEnded = false
        }
    }

    private var kind: OutcomeNote.Kind {
        switch sketch.last {
        case .panicSendOnClosed, .panicCloseOfClosed, .panicInWaitingSend: .bad
        case .senderParked, .receiverParked: .wait
        default: loopEnded ? .good : .plain
        }
    }

    private var loopNote: String {
        lang.t("The channel is closed and empty: `for range` ends, and the program goes on to the next line.", "O canal está fechado e vazio: o `for range` termina, e o programa segue para a linha seguinte.")
    }

    private func note(_ event: ChannelSketch.Event) -> String {
        if loopEnded, event == sketch.last { return loopNote }
        return switch event {
        case .idle:
            lang.t("Three values are already in the channel. Close it before or after reading them.", "Três valores já estão no canal. Feche antes ou depois de ler.")
        case .received(let value), .handed(let value), .receivedAndRefilled(let value, _):
            sketch.isClosed
                ? lang.t("Closed, and it still delivers: \(value) was sent before the `close`.", "Fechado, e ainda entrega: o \(value) foi enviado antes do `close`.")
                : lang.t("\(value) came from a real send, so `ok` is `true`.", "O \(value) veio de um envio de verdade, e por isso `ok` é `true`.")
        case .stored(let value):
            lang.t("\(value) fit in a slot.", "O \(value) coube numa casa.")
        case .senderParked:
            lang.t("The channel is full: the sender waits for a slot.", "O canal está cheio: quem envia espera uma vaga.")
        case .receiverParked:
            lang.t("Open and empty: the receiver waits, because a value may still come.", "Aberto e vazio: quem recebe espera, porque ainda pode vir um valor.")
        case .closed:
            lang.t("`close` erased nothing. It only says that no more values will be sent.", "O `close` não apagou nada. Ele só diz que não vem mais valor nenhum.")
        case .closedWakingReceiver:
            lang.t("The `close` woke the waiting receiver, with `0` and `false`.", "O `close` acordou quem esperava, com `0` e `false`.")
        case .drained:
            lang.t("Closed and empty: `0 false`, without waiting, as many times as you ask.", "Fechado e vazio: `0 false`, sem esperar, quantas vezes você pedir.")
        case .panicSendOnClosed:
            lang.t("`panic: send on closed channel`. The program would end here; the drawing stays as it was.", "`panic: send on closed channel`. O programa acabaria aqui; o desenho fica como estava.")
        case .panicInWaitingSend:
            lang.t("Closing with a send still waiting brings down that goroutine: `panic: send on closed channel`. The drawing stays as it was.", "Fechar com um envio ainda à espera derruba aquela goroutine: `panic: send on closed channel`. O desenho fica como estava.")
        case .panicCloseOfClosed:
            lang.t("`panic: close of closed channel`. A channel closes only once.", "`panic: close of closed channel`. Um canal só fecha uma vez.")
        }
    }
}

// MARK: select

private struct SelectReadyFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var ready: Set<Int> = [0, 2]
    @State private var fallback = SelectSketch.Fallback.none
    @State private var outcome: SelectSketch.Outcome?
    @State private var counts = [0, 0, 0]
    @State private var clock: Double = 0

    private static let wait = 2.0
    private var parked: Bool { outcome == .parked }

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Besides the channels", "Além dos canais"), selection: $fallback, options: [
                (.none, lang.t("channels only", "só os canais")), (.default, "default"), (.timeout, lang.t("2 s timeout", "prazo de 2 s")),
            ])
            VStack(alignment: .leading, spacing: 5) {
                code("select {")
                ForEach(0..<3, id: \.self) { row($0) }
                extra
                code("}")
            }
            .frame(maxWidth: 500 * scale.figureScale)
            HStack(spacing: 10) {
                Button(lang.t("Run the select", "Rodar o select")) { run() }.disabled(parked)
                Button(lang.t("Run it 300 times", "Rodar 300 vezes")) { runMany() }.disabled(parked || ready.isEmpty)
            }
            .figureControls()
            OutcomeNote(kind: parked ? .wait : outcome == .fallback ? .plain : outcome == nil ? .plain : .good, text: note, reserving: notes)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: outcome)
        .onChange(of: fallback) { outcome = nil; clock = 0 }
        .task(id: parked && fallback == .timeout) {
            guard parked, fallback == .timeout else { return }
            while clock < Self.wait, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                clock += 0.05
            }
            if !Task.isCancelled, parked { outcome = .fallback }
        }
    }

    private func code(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(TokenPalette.keyword)
    }

    private func row(_ index: Int) -> some View {
        let name = ["a", "b", "c"][index], won = outcome == .channel(index)
        let most = max(counts.max() ?? 0, 1)
        return HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { ready.contains(index) }, set: { toggle(index, $0) })) {
                Text(verbatim: "case v := <-\(name):")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: won ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(ready.contains(index) ? Theme.text : Theme.secondary)
                    .fixedSize()
            }
            .toggleStyle(.namedSwitch)
            .figureControls(from: .mini)
            .accessibilityLabel(lang.t("Channel \(name) has a value", "O canal \(name) tem valor"))
            GeometryReader { box in
                Capsule().fill(TokenPalette.type.opacity(0.55))
                    .frame(width: counts[index] == 0 ? 0 : max(box.size.width * CGFloat(counts[index]) / CGFloat(most), 4), height: 7)
                    .frame(maxHeight: .infinity)
            }
            .accessibilityHidden(true)
            Text(verbatim: "\(counts[index])")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText())
                .frame(width: 34 * scale.figureScale, alignment: .trailing)
                .accessibilityLabel(lang.t("chosen ", "escolhido ") + lang.many(counts[index], "time", "times", "vez", "vezes"))
        }
        .padding(.horizontal, 10)
        .frame(height: 30 * scale.figureScale)
        .tintedBox(won ? Theme.pass : Theme.tertiary, lit: won)
    }

    private var extra: some View {
        let won = outcome == .fallback
        return HStack(spacing: 10) {
            if fallback == .none {
                FigureNote(lang.t("no `default`: with nothing ready, it waits", "sem `default`: com nada pronto, espera"))
            } else {
                Text(verbatim: fallback == .default ? "default:" : "case <-time.After(2 * time.Second):")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: won ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            if fallback == .timeout {
                ProgressView(value: min(clock, Self.wait), total: Self.wait).frame(width: 60).tint(Theme.warn)
                    .accessibilityLabel(lang.t("Time waited", "Tempo de espera"))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30 * scale.figureScale)
        .tintedBox(won ? Theme.pass : Theme.tertiary, lit: won, dashed: fallback == .none)
    }

    private func toggle(_ index: Int, _ on: Bool) {
        if on { ready.insert(index) } else { ready.remove(index) }
        guard parked, on else {
            if !parked { outcome = nil }
            return
        }
        // The one that was blocked wakes up with the channel that became ready.
        outcome = .channel(index)
        counts[index] += 1
    }

    private func run() {
        clock = 0
        var random = SystemRandomNumberGenerator()
        outcome = SelectSketch.run(ready: ready, fallback: fallback, using: &random)
        if case .channel(let index) = outcome { counts[index] += 1 }
    }

    private func runMany() {
        var random = SystemRandomNumberGenerator(), next = counts
        for _ in 0..<300 {
            if case .channel(let index) = SelectSketch.run(ready: ready, fallback: fallback, using: &random) { next[index] += 1 }
        }
        withAnimation(still ? nil : .smooth) { counts = next }
        outcome = nil
    }

    private var note: String {
        guard let outcome else { return counts == [0, 0, 0] ? notes[0] : notes[1] }
        switch outcome {
        case .channel(let index):
            let name = ["a", "b", "c"][index]
            return ready.count > 1
                ? lang.t("More than one channel was ready, and the draw picked `\(name)`. The ones left out keep their values.", "Mais de um canal estava pronto, e o sorteio deu `\(name)`. Quem ficou de fora guarda o seu valor.")
                : lang.t("Only `\(name)` was ready: its case runs.", "Só o `\(name)` estava pronto: o caso dele roda.")
        case .fallback: return fallback == .default ? notes[3] : notes[4]
        case .parked: return fallback == .timeout ? notes[5] : notes[2]
        }
    }

    private var notes: [String] {
        [lang.t("A channel that is switched on has a value waiting. Run the `select`.", "Um canal ligado tem um valor à espera. Rode o `select`."),
         lang.t("Each ready channel gets close to the same share: the order of the cases doesn't matter.", "Cada canal pronto fica perto da mesma parte: a ordem dos casos não conta."),
         lang.t("Nothing is ready: the goroutine stops here. Switch a channel on to wake it.", "Nada está pronto: a goroutine para aqui. Ligue um canal para acordá-la."),
         lang.t("Nothing was ready, so `default` ran at once, without stopping.", "Nada estava pronto, e o `default` rodou na hora, sem parar."),
         lang.t("Two seconds went by with nothing ready: the timer's channel got its value, and its case ran.", "Passaram dois segundos sem nada pronto: o canal do relógio recebeu o valor dele, e o caso rodou."),
         lang.t("Nothing is ready. The clock is one more channel: the first to be ready wins.", "Nada está pronto. O relógio é mais um canal: vence o primeiro a ficar pronto.")]
    }
}
