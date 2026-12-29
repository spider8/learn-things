import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// O que um TCP real faz a mais, menos o congestionamento.
enum RealFigures: String, FigureGroup {
    case checksum = "internet-checksum"
    case nagle = "nagle-delayed-ack"
    case estimator = "rto-estimator"
    case timeWait = "time-wait"

    var body: some View {
        switch self {
        case .checksum: ChecksumFigure()
        case .nagle: NagleFigure()
        case .estimator: EstimatorFigure()
        case .timeWait: TimeWaitFigure()
        }
    }
}

// MARK: internet-checksum

/// O cabeçalho IP do SYN num ponto do caminho, com o que o aluno estragou.
nonisolated struct DamagedHeader: Hashable {
    enum Stage: Hashable, CaseIterable { case ana, router, web }

    let stage: Stage
    private(set) var words: [UInt16]

    /// A palavra do checksum.
    static let slot = 5

    /// Quem calcula deixa o campo em zero; quem confere soma o campo junto.
    init(stage: Stage) {
        self.stage = stage
        words = InternetChecksum.words(SYNFrame(afterRouter: stage != .ana).ip)
        if stage != .web { words[Self.slot] = 0 }
    }

    var sum: UInt32 { InternetChecksum.sum(words) }
    var folded: UInt16 { InternetChecksum.fold(sum) }
    var accepted: Bool { folded == 0xFFFF }
    var untouched: Bool { self == DamagedHeader(stage: stage) }

    mutating func flip(_ word: Int, _ bit: Int) { words[word] ^= 1 << (15 - bit) }

    /// Metade da origem troca de lugar com metade do destino.
    mutating func swap() { words.swapAt(6, 8) }

    /// O mesmo bit em duas palavras: numa vai de 0 para 1, na outra de 1 para 0.
    mutating func cancel() {
        let bit = (words[7] ^ words[9]).leadingZeroBitCount
        guard bit < 16 else { return }
        flip(7, bit)
        flip(9, bit)
    }
}

private struct ChecksumFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var header = DamagedHeader(stage: .ana)

    private var names: [String] {
        let source = lang.t("source", "origem"), destination = lang.t("dest.", "destino")
        return [lang.t("version", "versão"), lang.t("length", "tamanho"), "id", "DF", "TTL", "checksum", source, source, destination, destination]
    }

    var body: some View {
        let s = scale.figureScale, original = DamagedHeader(stage: header.stage)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Who does the sum", "Quem soma"), selection: Binding(get: { header.stage }, set: { header = DamagedHeader(stage: $0) }), options: [
                (.ana, lang.t("ana computes", "ana calcula")), (.router, lang.t("r1 redoes it", "r1 refaz")), (.web, lang.t("web checks", "web confere")),
            ])
            VStack(spacing: 3) {
                heads
                ForEach(header.words.indices, id: \.self) { word in
                    let changed = header.words[word] ^ original.words[word]
                    columns {
                        label(names[word], Theme.secondary, mono: false)
                    } bits: {
                        ForEach(0..<16, id: \.self) { bit in
                            cell(word, bit, changed: changed >> (15 - bit) & 1 == 1).padding(.trailing, bit == 7 ? 3 : 0)
                        }
                    } value: {
                        label(hex(UInt32(header.words[word])), changed == 0 ? Theme.text : SegmentPalette.lost)
                    } sum: {
                        label(hex(InternetChecksum.sum(Array(header.words.prefix(word + 1)))), Theme.secondary)
                    }
                }
            }
            .frame(maxWidth: 520 * s)
            FigureReadout(entries: [
                .init(lang.t("sum", "soma"), hex(header.sum)),
                .init(lang.t("carry added back", "somando o vai-um"), hex(UInt32(header.folded))),
                header.stage == .web
                    ? .init(lang.t("must be FFFF", "tem de dar FFFF"), header.accepted ? lang.t("accepts", "aceita") : lang.t("drops", "descarta"), header.accepted ? Theme.pass : Theme.fail)
                    : .init(lang.t("bits flipped", "bits virados"), hex(UInt32(~header.folded)), SegmentPalette.color(.data)),
            ])
            FigureNote(note(header), reserving: reserved, lines: .center).frame(maxWidth: 520 * s)
            FlowLayout(spacing: 8) {
                Button(lang.t("Flip one bit", "Virar um bit")) { damage { $0.flip(4, 6) } }
                Button(lang.t("Swap two words", "Trocar duas palavras")) { damage { $0.swap() } }
                Button(lang.t("Two errors that cancel", "Dois erros que se anulam")) { damage { $0.cancel() } }
                Button(lang.t("Restore", "Restaurar")) { header = original }.disabled(header.untouched)
            }
            .controlSize(.small)
        }
    }

    /// O estrago acontece no caminho, e quem pode notar é web.
    private func damage(_ change: (inout DamagedHeader) -> Void) {
        if header.stage != .web { header = DamagedHeader(stage: .web) }
        change(&header)
    }

    private var heads: some View {
        columns { label(" ", Theme.secondary) } bits: {
            label(lang.t("click to flip", "clique para virar"), Theme.secondary, mono: false).frame(maxWidth: .infinity, alignment: .leading)
        } value: { label(lang.t("word", "palavra"), Theme.secondary, mono: false) } sum: { label(lang.t("sum", "soma"), Theme.secondary, mono: false) }
    }

    private func columns(@ViewBuilder name: () -> some View, @ViewBuilder bits: () -> some View, @ViewBuilder value: () -> some View, @ViewBuilder sum: () -> some View) -> some View {
        let s = scale.figureScale
        return HStack(spacing: 4) {
            name().frame(width: 54 * s, alignment: .trailing)
            HStack(spacing: 1) { bits() }.frame(maxWidth: .infinity)
            value().frame(width: 38 * s, alignment: .trailing)
            sum().frame(width: 38 * s, alignment: .trailing)
        }
    }

    private func cell(_ word: Int, _ bit: Int, changed: Bool) -> some View {
        let on = header.words[word] >> (15 - bit) & 1 == 1
        let tint = changed ? SegmentPalette.lost : word == DamagedHeader.slot ? SegmentPalette.color(.data) : SegmentPalette.color(.ack)
        return Button { header.flip(word, bit) } label: {
            Text(on ? "1" : "0")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(on || changed ? tint : Theme.secondary)
                .fixedSize()
                .frame(maxWidth: .infinity)
                .frame(height: 18 * scale.figureScale)
                .background(tint.opacity(changed ? 0.35 : on ? 0.2 : 0.05), in: .rect(cornerRadius: 2))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(names[word]), bit \(bit + 1): \(on ? 1 : 0)")
    }

    private func label(_ text: String, _ tint: Color, mono: Bool = true) -> some View {
        Text(verbatim: text)
            .font(Theme.scaled(mono ? 11 : 10.5, scale: scale, maxFactor: 1.4, weight: mono ? .medium : .regular, design: mono ? .monospaced : .default))
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize()
    }

    private func hex(_ value: UInt32) -> String { String(format: "%04X", value) }

    private func note(_ header: DamagedHeader) -> String {
        switch header.stage {
        case .ana:
            lang.t("With the checksum field at zero, ana adds the ten words, adds the carry back, and flips every bit. The result goes into the field.",
                   "Com o campo do checksum em zero, ana soma as dez palavras, soma o vai-um de volta e vira todos os bits. O resultado vai para o campo.")
        case .router:
            lang.t("The TTL fell from 64 to 63, so the old checksum no longer fits. The router redoes it at every hop.",
                   "O TTL caiu de 64 para 63, e o checksum antigo não serve mais. A cada salto, o roteador refaz a conta.")
        case .web where header.untouched:
            lang.t("web adds everything, checksum included. An intact header always gives **FFFF**. Now damage it.",
                   "web soma tudo, com o checksum junto. Um cabeçalho intacto dá sempre **FFFF**. Agora estrague-o.")
        case .web where header.accepted:
            lang.t("The header is **wrong**, and the sum still gives FFFF. Addition does not see order, or two errors that cancel out.",
                   "O cabeçalho está **errado**, e a soma continua dando FFFF. Ela não enxerga a ordem, nem dois erros que se anulam.")
        case .web:
            lang.t("The sum is no longer FFFF. web **drops** the datagram, and to the sender it looks like a loss.",
                   "A soma não dá mais FFFF. web **descarta** o datagrama, e para o emissor é como uma perda.")
        }
    }

    private var reserved: [String] { DamagedHeader.Stage.allCases.map { note(DamagedHeader(stage: $0)) } }
}

// MARK: nagle-delayed-ack

private struct NagleFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var writes = 2
    @State private var nagle = true
    @State private var delayed = true

    var body: some View {
        let story = NagleStory(SmallWrites(writes: writes, nagle: nagle, delayedAck: delayed), lang: lang)
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("small writes", "escritas pequenas"))
                    FigurePicker(label: lang.t("Small writes", "Escritas pequenas"), selection: $writes, options: [(2, "2"), (6, "6")])
                }
                Toggle(lang.t("Nagle on ana", "Nagle em ana"), isOn: $nagle)
                Toggle(lang.t("delayed ack on web", "ack atrasado em web"), isOn: $delayed)
            }
            .toggleStyle(.checkbox)
            .controlSize(.small)
            FigureSteps(notes: story.notes, pace: .milliseconds(2200)) { step in
                WireDrawing(script: story.script, reached: story.stops[step], unit: 2.4, patience: 90, viewport: 300)
            }
            .id([writes, nagle ? 1 : 0, delayed ? 1 : 0])
            comparison
        }
    }

    /// As quatro combinações lado a lado, com a escolhida acesa.
    private var comparison: some View {
        let cases = [(false, false), (false, true), (true, false), (true, true)]
        return FigureTable(
            header: ["Nagle", lang.t("Delayed ack", "Ack atrasado"), lang.t("web has it all", "web tem tudo"), lang.t("Segments", "Segmentos")],
            rows: cases.map { nagle, delayed in
                let run = SmallWrites(writes: writes, nagle: nagle, delayedAck: delayed)
                return [mark(nagle), mark(delayed), Numbers.ms(run.complete, language: lang), "\(run.segments.count)"]
            },
            trailing: [2, 3], selected: cases.firstIndex { $0 == (nagle, delayed) })
    }

    private func mark(_ on: Bool) -> String { on ? lang.t("on", "ligado") : lang.t("off", "desligado") }
}

/// O roteiro da troca, um passo por instante; as escritas seguidas são um passo só.
struct NagleStory {
    let script: WireScript
    private(set) var notes: [String] = []
    private(set) var stops: [Int] = []

    init(_ run: SmallWrites, lang: AppLanguage) {
        var script = WireScript(lanes: ["ana", "web"])
        for segment in run.segments {
            let pieces = lang.many(segment.pieces, "piece", "pieces", "pedaço", "pedaços")
            let (label, tint) = segment.outbound ? (pieces, SegmentPalette.color(.data))
                : segment.response ? (lang.t("response", "resposta"), SegmentPalette.color(.fin)) : ("ACK", SegmentPalette.color(.ack))
            script.send(.init(from: segment.outbound ? 0 : 1, to: segment.outbound ? 1 : 0, label: label, tint: tint), sent: segment.sent, arrival: segment.arrival)
        }
        let held = run.moments.filter { if case .writes(_, true) = $0.happening { true } else { false } }
        if let last = held.last {
            script.insert(.init(time: last.time, item: .happens(lane: 0, lang.t("holds \(held.count)", "segura \(held.count)"))))
        }
        let late = run.moments.first { $0.happening == .acks(late: true) }
        if let late, let wait = run.moments.first(where: { $0.happening == .waits }),
           let from = script.entries.lastIndex(where: { $0.time == wait.time }), let to = script.entries.firstIndex(where: { $0.time == late.time }) {
            script.waits = [.init(lane: 1, from: from, to: to, label: Numbers.ms(SmallWrites.patience, language: lang))]
        }
        self.script = script

        var groups: [[SmallWrites.Moment]] = []
        for moment in run.moments {
            if let last = groups.last?.last, Self.joins(last, moment) { groups[groups.count - 1].append(moment) } else { groups.append([moment]) }
        }
        for group in groups {
            let time = group.last!.time
            notes.append("**\(Numbers.ms(time, language: lang)).** " + Self.note(group.map(\.happening), stalled: late != nil, lang))
            stops.append(script.entries.lastIndex { $0.time <= time } ?? 0)
        }
    }

    private static func joins(_ last: SmallWrites.Moment, _ next: SmallWrites.Moment) -> Bool {
        if last.time == next.time { return true }
        switch (last.happening, next.happening) {
        case (.writes(let index, let held), .writes(_, let holding)): return index > 1 && held == holding
        // As chegadas de escritas seguidas, a 1 ms uma da outra.
        case (.arrives, .arrives), (.acks(late: false), .arrives), (.waits, .arrives): return next.time - last.time == 1
        default: return false
        }
    }

    private static func note(_ group: [SmallWrites.Happening], stalled: Bool, _ lang: AppLanguage) -> String {
        let held = group.count { if case .writes(_, true) = $0 { true } else { false } }
        let released = group.firstNonNil { if case .releases(let count) = $0 { count } else { nil } }
        if group.contains(.answered) { return lang.t("ana has the response.", "ana tem a resposta.") }
        if group.contains(.responds) { return lang.t("web has everything and answers at once. The response carries the ack.", "web tem tudo e responde na hora. A resposta leva o ack.") }
        if let released {
            return released == 1 ? lang.t("The ack arrives, nothing is in flight, and the held piece may leave.", "O ack chega, não há mais nada em voo, e o pedaço preso pode sair.")
                : lang.t("The ack arrives, and \(released == 1 ? "the held piece leaves" : "the \(released) held pieces leave **together**, in one segment").", "O ack chega, e \(released == 1 ? "o pedaço preso sai" : "os \(released) pedaços presos saem **juntos**, num segmento só").")
        }
        if group.contains(.acks(late: true)) {
            return lang.t("40 ms went by with nothing to say, and the ack goes alone. ana spent all of them waiting.", "Passaram 40 ms sem nada a dizer, e o ack vai sozinho. ana passou todos eles esperando.")
        }
        if group.contains(.waits) {
            return stalled
                ? lang.t("web has the first piece and holds the ack, to send it along with something. ana holds the rest until an ack comes. **Each waits for the other.**",
                         "web tem o primeiro pedaço e segura o ack, para mandá-lo junto com alguma coisa. ana segura o resto até vir um ack. **Uma espera pela outra.**")
                : lang.t("web holds the ack for up to 40 ms, to send it along with something.", "web segura o ack por até 40 ms, para mandá-lo junto com alguma coisa.")
        }
        if group.contains(.acks(late: false)) { return lang.t("web acknowledges what it got, at once.", "web confirma o que recebeu, na hora.") }
        if held > 0 {
            return held == 1 ? lang.t("Second piece. The first is still in flight, so Nagle **holds** this one.", "Segundo pedaço. O primeiro ainda está em voo, então o Nagle **segura** este.")
                : lang.t("Five more pieces. The first is still in flight, so Nagle **holds** them all.", "Mais cinco pedaços. O primeiro ainda está em voo, então o Nagle **segura** todos.")
        }
        if group.contains(.writes(1, held: false)) { return lang.t("The program writes the first piece. Nothing is in flight, so it leaves.", "O programa escreve o primeiro pedaço. Não há nada em voo, e ele sai.") }
        return lang.t("Without Nagle, each write is a segment, with 40 bytes of headers for each tiny piece.", "Sem o Nagle, cada escrita é um segmento, com 40 bytes de cabeçalho para cada pedacinho.")
    }
}

private extension Sequence {
    func firstNonNil<T>(_ transform: (Element) -> T?) -> T? {
        for element in self { if let value = transform(element) { return value } }
        return nil
    }
}

// MARK: rto-estimator

private struct EstimatorFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var samples = Self.example
    @State private var floor = 0.0
    @State private var karn = false
    @State private var step = 0

    private static let example: [Double] = [42, 42, 42, 42, 120, 120, 120, 42]
    private static let highest = 270.0
    private enum Ink {
        static let sample = SegmentPalette.color(.data)
        static let smoothed = SegmentPalette.color(.ack)
        static let timeout = SegmentPalette.retransmit
        static let spurious = SegmentPalette.lost
    }

    var body: some View {
        let steps = RetransmissionTimeout(samples: samples, floor: floor, karn: karn).steps, s = scale.figureScale
        let now = min(photographed ?? step, steps.count - 1)
        VStack(spacing: 14) {
            chart(steps, now)
            FigureLegend(entries: [
                .init(lang.t("sample R", "amostra R"), Ink.sample), .init("SRTT", Ink.smoothed), .init(lang.t("RTO in effect", "RTO em vigor"), Ink.timeout),
                .init(lang.t("resent for nothing", "reenviado à toa"), Ink.spurious),
            ])
            arithmetic(steps, now)
            FigureNote(note(steps, now), reserving: reserved, lines: .center).frame(maxWidth: 560 * s)
            FigurePlayer(step: $step, count: samples.count, pace: .milliseconds(1400))
            FlowLayout(spacing: 14) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("lowest RTO", "RTO mínimo"))
                    FigurePicker(label: lang.t("Lowest RTO", "RTO mínimo"), selection: $floor, options: [(0, lang.t("none", "nenhum")), (200, "200 ms"), (1000, "1 s")])
                }
                Toggle(lang.t("Karn's rule", "regra de Karn"), isOn: $karn).toggleStyle(.checkbox)
                Button(lang.t("Original samples", "Amostras originais")) { samples = Self.example }.disabled(samples == Self.example)
            }
            .controlSize(.small)
        }
        .frame(maxWidth: 560 * s)
    }

    /// Cada coluna mostra o RTO que valia quando a amostra dela chegou; a última é o que vale para a próxima.
    private func chart(_ steps: [RetransmissionTimeout.Step], _ now: Int) -> some View {
        let high = floor == 1000, top = high ? 1200.0 : 280, s = scale.figureScale, seen = Array(steps.prefix(now + 1))
        let timeouts = ([1000] + seen.map(\.timeout)).map { min($0, top) }, smoothed = seen.map(\.smoothed)
        let edges = smoothed.indices.flatMap { [($0, Double($0) + 1.5), ($0, Double($0) + 2.5)] }
        return PlotArea(x: 0.5...9.5, y: 0...top, xTicks: (1...8).map(Double.init), yTicks: high ? [0, 500, 1000] : [0, 100, 200],
                        xTitle: lang.t("sample", "amostra"), yTitle: "ms", height: 200, gutter: 30, format: { Numbers.integer(Int($0), language: lang) }) { plot in
            Theme.text.opacity(0.06).frame(width: plot.size.width / 9).position(x: plot(Double(now) + 1, 0).x, y: plot.size.height / 2)
            plot.area(edges.map { ($0.1, timeouts[$0.0 + 1]) }, down: edges.map { ($0.1, smoothed[$0.0]) }).fill(Ink.timeout.opacity(0.13))
            plot.steps(timeouts, from: 0.5).stroke(Ink.timeout, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            plot.steps(smoothed, from: 1.5).stroke(Ink.smoothed, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            if !high { text("1 s", Ink.timeout).position(x: plot(1, 0).x, y: 11 * s) }
            ForEach(samples.indices, id: \.self) { index in dot(index, plot, late: index <= now && steps[index].spurious, seen: index <= now) }
        }
    }

    private func dot(_ index: Int, _ plot: PlotScale, late: Bool, seen: Bool) -> some View {
        PlotDot(tint: seen ? (late ? Ink.spurious : Ink.sample) : Theme.tertiary, side: 13 * scale.figureScale, hollow: !seen)
            .frame(width: 30 * scale.figureScale, height: 30 * scale.figureScale)
            .contentShape(.circle)
            .position(plot(Double(index) + 1, samples[index]))
            .gesture(DragGesture(coordinateSpace: .named(PlotScale.space)).onChanged { drag in
                move(index, to: plot.value(at: drag.location).y.rounded())
                step = max(step, index)
            })
            .accessibilityElement()
            .accessibilityLabel(lang.t("Sample \(index + 1)", "Amostra \(index + 1)"))
            .accessibilityValue(Numbers.ms(Int(samples[index]), language: lang))
            .accessibilityAdjustableAction { move(index, to: samples[index] + ($0 == .increment ? 10 : -10)) }
    }

    private func move(_ index: Int, to value: Double) { samples[index] = min(max(value, 5), Self.highest) }

    /// A conta da amostra atual, com os números no lugar das letras.
    private func arithmetic(_ steps: [RetransmissionTimeout.Step], _ now: Int) -> some View {
        let current = steps[now], before = now > 0 ? steps[now - 1] : nil, r = number(current.sample)
        let out = lang.t("sample thrown out", "amostra descartada")
        let sums: (String, String, String) = if current.discarded {
            (out, out, "2 × \(number(current.before))")
        } else if let before, before.smoothed > 0 {
            ("3/4 × \(number(before.variation)) + 1/4\u{A0}×\u{A0}|\u{2060}\(number(before.smoothed))\u{A0}−\u{A0}\(r)|", "7/8 × \(number(before.smoothed)) + 1/8 × \(r)", timeoutSum(current))
        } else {
            ("\(r) ÷ 2", r, timeoutSum(current))
        }
        return Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 4) {
            sumRow("RTTVAR", sums.0, current.variation, Theme.text)
            sumRow("SRTT", sums.1, current.smoothed, Ink.smoothed)
            sumRow("RTO", sums.2, current.timeout, Ink.timeout)
        }
        .frame(maxWidth: 350 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private func sumRow(_ name: String, _ sum: String, _ result: Double, _ tint: Color) -> some View {
        GridRow {
            text(name, tint)
            // A conta da variação quebra com letra grande, e o lugar das duas linhas já fica guardado.
            ZStack(alignment: .topLeading) {
                if name == "RTTVAR" { term(Self.longestSum).hidden().accessibilityHidden(true) }
                term(sum)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            text(number(result), tint).gridColumnAlignment(.trailing)
        }
    }

    private static let longestSum = "3/4 × 59,06 + 1/4\u{A0}×\u{A0}|\u{2060}61,55\u{A0}−\u{A0}120|"

    private func term(_ sum: String) -> some View {
        Text(verbatim: sum)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func timeoutSum(_ step: RetransmissionTimeout.Step) -> String {
        step.smoothed + 4 * step.variation < floor ? lang.t("the floor", "o mínimo") : "\(number(step.smoothed)) + 4 × \(number(step.variation))"
    }

    private func text(_ text: String, _ tint: Color) -> some View {
        Text(verbatim: text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced)).foregroundStyle(tint).fixedSize()
    }

    private func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale)) }

    private func note(_ steps: [RetransmissionTimeout.Step], _ now: Int) -> String {
        let current = steps[now], before = now > 0 ? steps[now - 1] : nil
        let late = lang.t("The ack took \(number(current.sample)) ms and the RTO was \(number(current.before)): the segment was resent **for nothing**. ",
                          "O ack levou \(number(current.sample)) ms e o RTO era \(number(current.before)): o segmento foi reenviado **à toa**. ")
        if current.discarded {
            return late + lang.t("Karn throws the sample out, because nobody knows which copy the ack answers, and the RTO doubles.",
                                 "Karn descarta a amostra, porque não se sabe a qual cópia o ack responde, e o RTO dobra.")
        }
        if current.spurious { return late + lang.t("The variation jumps, and the RTO with it.", "A variação salta, e o RTO com ela.") }
        guard let before, before.smoothed > 0 else {
            return lang.t("The first sample. There is no history, so half of it stands in for the variation.", "A primeira amostra. Não há história, e metade dela faz as vezes da variação.")
        }
        let distance = current.sample - before.smoothed
        if abs(distance) < 5 {
            return lang.t("One more sample like the average. The variation shrinks, and the RTO comes down toward the round trip.", "Mais uma amostra parecida com a média. A variação encolhe, e o RTO desce em direção à ida e volta.")
        }
        if distance < 0 {
            return lang.t("The ack came back **fast**, and it still counts as variation: for the formula, a drop is as much a surprise as a rise.", "O ack voltou **rápido**, e isso também conta como variação: para a fórmula, cair é tanta surpresa quanto subir.")
        }
        return lang.t("The average moves only one eighth of the way. The variation reacts faster, and it weighs four times as much.", "A média anda só um oitavo do caminho. A variação reage mais depressa, e pesa quatro vezes mais.")
    }

    private var reserved: [String] { [note(RetransmissionTimeout(samples: Self.example, karn: true).steps, 4)] }
}

// MARK: time-wait

/// O fim de uma conexão que ana fecha primeiro: o último ack chega, se perde, ou se perde sem TIME_WAIT.
nonisolated struct LastAck {
    enum Case: CaseIterable, Hashable {
        case arrives, lost, gone

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .arrives: lang.t("It arrives", "Chega")
            case .lost: lang.t("It is lost", "Se perde")
            case .gone: lang.t("No TIME_WAIT", "Sem TIME_WAIT")
            }
        }
    }

    struct Segment: Hashable {
        let sent: Int
        /// `nil` se se perdeu.
        let arrival: Int?
        let fromAna: Bool
        let label: String
        var again = false
    }

    struct Moment: Hashable {
        let time: Int
        let ana: TCPState
        let web: TCPState
    }

    let segments: [Segment]
    let moments: [Moment]
    /// O TIME_WAIT de ana, de quando começou a contar pela última vez até o fim.
    let wait: ClosedRange<Int>?

    static let patience = 60_000

    static func of(_ chosen: Case) -> LastAck {
        let close = [Segment(sent: 0, arrival: 21, fromAna: true, label: "FIN"), Segment(sent: 21, arrival: 42, fromAna: false, label: "ACK+FIN")]
        let start = [Moment(time: 0, ana: .finWait1, web: .established), Moment(time: 21, ana: .finWait1, web: .lastAck)]
        let dies = Segment(sent: 42, arrival: nil, fromAna: true, label: "ACK"), again = Segment(sent: 1021, arrival: 1042, fromAna: false, label: "FIN", again: true)
        switch chosen {
        case .arrives:
            return LastAck(
                segments: close + [Segment(sent: 42, arrival: 63, fromAna: true, label: "ACK")],
                moments: start + [Moment(time: 42, ana: .timeWait, web: .lastAck), Moment(time: 63, ana: .timeWait, web: .closed), Moment(time: 42 + patience, ana: .closed, web: .closed)],
                wait: 42...42 + patience)
        case .lost:
            return LastAck(
                segments: close + [dies, again, Segment(sent: 1042, arrival: 1063, fromAna: true, label: "ACK", again: true)],
                moments: start + [
                    Moment(time: 42, ana: .timeWait, web: .lastAck), Moment(time: 1021, ana: .timeWait, web: .lastAck), Moment(time: 1042, ana: .timeWait, web: .lastAck),
                    Moment(time: 1063, ana: .timeWait, web: .closed), Moment(time: 1042 + patience, ana: .closed, web: .closed),
                ],
                wait: 1042...1042 + patience)
        case .gone:
            return LastAck(
                segments: close + [dies, again, Segment(sent: 1042, arrival: 1063, fromAna: true, label: "RST")],
                moments: start + [
                    Moment(time: 42, ana: .closed, web: .lastAck), Moment(time: 1021, ana: .closed, web: .lastAck), Moment(time: 1042, ana: .closed, web: .lastAck), Moment(time: 1063, ana: .closed, web: .closed),
                ],
                wait: nil)
        }
    }

    static func notes(_ chosen: Case, _ lang: AppLanguage) -> [String] {
        let start = [
            lang.t("ana closes first. The FIN says it has nothing more to send.", "ana fecha primeiro. O FIN diz que ela não tem mais nada a mandar."),
            lang.t("web confirms, closes too, and sends its own FIN. All it needs now is one last ack.", "web confirma, fecha também e manda o FIN dela. Agora só lhe falta um último ack."),
        ]
        switch chosen {
        case .arrives: return start + [
            lang.t("ana confirms web's FIN. It cannot know whether this ack will arrive, so it does not leave: **TIME_WAIT**.", "ana confirma o FIN de web. Ela não tem como saber se este ack vai chegar, e por isso não vai embora: **TIME_WAIT**."),
            lang.t("It arrived, and web forgets the connection. Nobody tells ana, so it keeps waiting.", "Chegou, e web esquece a conexão. Ninguém avisa ana, e ela continua esperando."),
            lang.t("60 s of silence. If web were still missing the ack, its FIN would have come back by now.", "60 s de silêncio. Se o ack ainda faltasse a web, o FIN dela já teria voltado."),
        ]
        case .lost: return start + [
            lang.t("ana confirms, but the ack is lost. Nothing tells ana so.", "ana confirma, mas o ack se perde. Nada avisa ana disso."),
            lang.t("One RTO went by. For web, the FIN was never confirmed, so it goes again.", "Passou um RTO. Para web, o FIN nunca foi confirmado, então ele sai de novo."),
            lang.t("ana **is still there**. It recognizes the FIN, repeats the ack, and starts counting the 60 s over.", "ana **ainda está lá**. Ela reconhece o FIN, repete o ack e recomeça a contar os 60 s."),
            lang.t("web closes properly. This is what TIME_WAIT is for.", "web fecha direito. É para isso que o TIME_WAIT serve."),
            lang.t("60 s after the last FIN, ana forgets the connection too.", "60 s depois do último FIN, ana também esquece a conexão."),
        ]
        case .gone: return start + [
            lang.t("This ana skips TIME_WAIT: it sends the ack and forgets the connection. The ack is lost.", "Esta ana pula o TIME_WAIT: manda o ack e esquece a conexão. O ack se perde."),
            lang.t("web repeats the FIN after one RTO, as before.", "web repete o FIN depois de um RTO, como antes."),
            lang.t("To ana, this FIN belongs to a connection that does not exist. The rule for that is to answer **RST**.", "Para ana, este FIN é de uma conexão que não existe. A regra para isso é responder **RST**."),
            lang.t("Where web expected an ack, it gets a reset. The conversation ended well, and from web's side it looks **aborted**.", "No lugar do ack que esperava, web recebe um reset. A conversa terminou bem, e do lado dela parece **abortada**."),
        ]
        }
    }
}

private struct TimeWaitFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = LastAck.Case.arrives

    var body: some View {
        let ending = LastAck.of(chosen), drawn = script(ending)
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("The last ack", "O último ack"), selection: $chosen, options: LastAck.Case.allCases.map { ($0, $0.name(lang)) })
            FigureSteps(notes: LastAck.notes(chosen, lang), pace: .milliseconds(2600)) { step in
                let moment = ending.moments[step]
                WireDrawing(script: drawn.script, reached: drawn.stops[step], states: [moment.ana.rawValue, moment.web.rawValue], unit: 1.2, patience: 90, viewport: 330)
            }
            .id(chosen)
        }
    }

    private func script(_ ending: LastAck) -> (script: WireScript, stops: [Int]) {
        var script = WireScript(lanes: ["ana", "web"])
        for segment in ending.segments {
            script.send(.init(from: segment.fromAna ? 0 : 1, to: segment.fromAna ? 1 : 0, label: segment.label, tint: tint(segment), lost: segment.arrival == nil),
                        sent: segment.sent, arrival: segment.arrival ?? 0)
        }
        func entry(at time: Int) -> Int? { script.entries.lastIndex { $0.time == time } }
        if let wait = ending.wait {
            script.insert(.init(time: wait.upperBound, item: .happens(lane: 0, lang.t("forgets", "esquece"))))
            script.waits.append(.init(lane: 0, from: entry(at: wait.lowerBound)!, to: script.entries.count - 1, label: "60 s", tint: SegmentPalette.color(.ack)))
        }
        if let from = entry(at: 21), let to = entry(at: 1021) {
            script.waits.append(.init(lane: 1, from: from, to: to, label: "RTO " + Numbers.ms(1000, language: lang)))
        }
        return (script, ending.moments.map { moment in script.entries.lastIndex { $0.time <= moment.time } ?? 0 })
    }

    private func tint(_ segment: LastAck.Segment) -> Color {
        if segment.again { return SegmentPalette.retransmit }
        if segment.label == "RST" { return SegmentPalette.color(.rst) }
        return SegmentPalette.color(segment.label.contains("FIN") ? .fin : .ack)
    }
}
