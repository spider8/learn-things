import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The connection on the inside: the opening, the acks and the sequence numbers.
enum ConnectionFigures: String, FigureGroup {
    case handshake = "handshake-segments"
    case acks = "cumulative-ack"
    case wrap = "seqno-wrap"

    var body: some View {
        switch self {
        case .handshake: HandshakeFigure()
        case .acks: CumulativeAckFigure()
        case .wrap: WrapFigure()
        }
    }
}

// MARK: handshake-segments

/// An opening told segment by segment. The numbers are relative, except in the old SYN, which uses the RFC's.
nonisolated struct Opening {
    enum Case: CaseIterable, Hashable {
        case normal, synLost, replyLost, oldSYN

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .normal: lang.t("Normal", "Normal")
            case .synLost: lang.t("SYN lost", "SYN perdido")
            case .replyLost: lang.t("SYN+ACK lost", "SYN+ACK perdido")
            case .oldSYN: lang.t("Old SYN", "SYN velho")
            }
        }
    }

    struct Segment: Hashable {
        let sent: Int
        /// `nil` if it got lost.
        let arrival: Int?
        let fromAna: Bool
        let flags: String
        let seq: Int
        var ack: Int?
        var bytes = 0
        var again = false
    }

    /// Each side's state after everything that happens at this instant.
    struct Moment: Hashable {
        let time: Int
        let ana: String
        let web: String
    }

    let segments: [Segment]
    let moments: [Moment]
    /// ana's timer that expired, from the first send to the repeat.
    var expired: (from: Int, to: Int)?

    static func of(_ chosen: Case) -> Opening {
        switch chosen {
        case .normal: Opening(
            segments: [
                Segment(sent: 2, arrival: 63, fromAna: true, flags: "SYN", seq: 0),
                Segment(sent: 63, arrival: 84, fromAna: false, flags: "SYN+ACK", seq: 0, ack: 1),
                Segment(sent: 84, arrival: 105, fromAna: true, flags: "ACK+FIN", seq: 1, ack: 1, bytes: 24),
                Segment(sent: 105, arrival: 126, fromAna: false, flags: "ACK", seq: 1, ack: 26),
                Segment(sent: 105, arrival: 126, fromAna: false, flags: "ACK+FIN", seq: 1, ack: 26),
                Segment(sent: 126, arrival: 147, fromAna: true, flags: "ACK", seq: 26, ack: 2),
            ],
            moments: [
                Moment(time: 2, ana: "SYN_SENT", web: "LISTEN"), Moment(time: 63, ana: "SYN_SENT", web: "SYN_RCVD"),
                Moment(time: 84, ana: "FIN_WAIT", web: "SYN_RCVD"), Moment(time: 105, ana: "FIN_WAIT", web: "LAST_ACK"),
                Moment(time: 126, ana: "CLOSED", web: "LAST_ACK"), Moment(time: 147, ana: "CLOSED", web: "CLOSED"),
            ])
        case .synLost: Opening(
            segments: [
                Segment(sent: 0, arrival: nil, fromAna: true, flags: "SYN", seq: 0),
                Segment(sent: 1000, arrival: 1021, fromAna: true, flags: "SYN", seq: 0, again: true),
                Segment(sent: 1021, arrival: 1042, fromAna: false, flags: "SYN+ACK", seq: 0, ack: 1),
                Segment(sent: 1042, arrival: 1063, fromAna: true, flags: "ACK", seq: 1, ack: 1),
            ],
            moments: [
                Moment(time: 0, ana: "SYN_SENT", web: "LISTEN"), Moment(time: 1000, ana: "SYN_SENT", web: "LISTEN"),
                Moment(time: 1021, ana: "SYN_SENT", web: "SYN_RCVD"), Moment(time: 1042, ana: "ESTABLISHED", web: "SYN_RCVD"),
                Moment(time: 1063, ana: "ESTABLISHED", web: "ESTABLISHED"),
            ], expired: (0, 1000))
        case .replyLost: Opening(
            segments: [
                Segment(sent: 0, arrival: 21, fromAna: true, flags: "SYN", seq: 0),
                Segment(sent: 21, arrival: nil, fromAna: false, flags: "SYN+ACK", seq: 0, ack: 1),
                Segment(sent: 1000, arrival: 1021, fromAna: true, flags: "SYN", seq: 0, again: true),
                Segment(sent: 1021, arrival: 1042, fromAna: false, flags: "SYN+ACK", seq: 0, ack: 1, again: true),
                Segment(sent: 1021, arrival: 1042, fromAna: false, flags: "ACK", seq: 1, ack: 1),
                Segment(sent: 1042, arrival: 1063, fromAna: true, flags: "ACK", seq: 1, ack: 1),
            ],
            moments: [
                Moment(time: 0, ana: "SYN_SENT", web: "LISTEN"), Moment(time: 21, ana: "SYN_SENT", web: "SYN_RCVD"),
                Moment(time: 1000, ana: "SYN_SENT", web: "SYN_RCVD"), Moment(time: 1021, ana: "SYN_SENT", web: "SYN_RCVD"),
                Moment(time: 1042, ana: "ESTABLISHED", web: "SYN_RCVD"), Moment(time: 1063, ana: "ESTABLISHED", web: "ESTABLISHED"),
            ], expired: (0, 1000))
        case .oldSYN: Opening(
            // Figure 8 of RFC 9293. The instants only give the order.
            segments: [
                Segment(sent: 0, arrival: 30, fromAna: true, flags: "SYN", seq: 90),
                Segment(sent: 14, arrival: 74, fromAna: true, flags: "SYN", seq: 100),
                Segment(sent: 30, arrival: 51, fromAna: false, flags: "SYN+ACK", seq: 300, ack: 91),
                Segment(sent: 51, arrival: 68, fromAna: true, flags: "RST", seq: 91),
                Segment(sent: 74, arrival: 95, fromAna: false, flags: "SYN+ACK", seq: 400, ack: 101),
                Segment(sent: 95, arrival: 116, fromAna: true, flags: "ACK", seq: 101, ack: 401),
            ],
            moments: [
                Moment(time: 0, ana: "CLOSED", web: "LISTEN"), Moment(time: 14, ana: "SYN_SENT", web: "LISTEN"),
                Moment(time: 30, ana: "SYN_SENT", web: "SYN_RCVD"), Moment(time: 51, ana: "SYN_SENT", web: "SYN_RCVD"),
                Moment(time: 68, ana: "SYN_SENT", web: "LISTEN"), Moment(time: 74, ana: "SYN_SENT", web: "SYN_RCVD"),
                Moment(time: 95, ana: "ESTABLISHED", web: "SYN_RCVD"), Moment(time: 116, ana: "ESTABLISHED", web: "ESTABLISHED"),
            ])
        }
    }

    static func notes(_ chosen: Case, _ lang: AppLanguage) -> [String] {
        switch chosen {
        case .normal: [
            lang.t("ana sends its number: SYN, seq 0. It now waits for web to repeat it back.", "ana manda o número dela: SYN, seq 0. Agora espera que web o devolva."),
            lang.t("One segment does two jobs: `ack 1` confirms ana's number, and the SYN carries web's.", "Um segmento faz dois serviços: o `ack 1` confirma o número de ana, e o SYN leva o de web."),
            lang.t("ana confirms web's number. The program had already written 24 bytes and closed, so data and FIN ride along.", "ana confirma o número de web. O programa já tinha escrito 24 bytes e fechado, então dados e FIN pegam carona."),
            lang.t("`ack 26` covers the 24 bytes and the FIN. web's program reads everything, closes, and web sends its own FIN.", "O `ack 26` cobre os 24 bytes e o FIN. O programa de web lê tudo e fecha, e web manda o FIN dela."),
            lang.t("ana has both FINs settled. The pocket network goes straight to CLOSED; a real TCP would stay in TIME_WAIT.", "Para ana os dois FINs estão acertados. A rede de bolso vai direto a CLOSED; um TCP real ficaria em TIME_WAIT."),
            lang.t("web's FIN is confirmed, and it closes too.", "O FIN de web está confirmado, e ela fecha também."),
        ]
        case .synLost: [
            lang.t("The SYN dies on the way. Nobody tells ana.", "O SYN morre no caminho. Ninguém avisa ana."),
            lang.t("1,000 ms without an ack. The timer expires and ana sends **the same SYN**: same number, seq 0.", "1.000 ms sem ack. O temporizador vence e ana manda **o mesmo SYN**: o mesmo número, seq 0."),
            lang.t("For web this is the first SYN it has ever seen.", "Para web, é o primeiro SYN que ela vê."),
            lang.t("ana sees its SYN confirmed: ESTABLISHED.", "ana vê o próprio SYN confirmado: ESTABLISHED."),
            lang.t("Now web sees its SYN confirmed too. The opening cost one RTO and repaired itself.", "Agora web também vê o dela confirmado. A abertura custou um RTO e se consertou sozinha."),
        ]
        case .replyLost: [
            lang.t("ana's SYN leaves, as always.", "O SYN de ana sai, como sempre."),
            lang.t("web accepts it, but the answer is lost. ana cannot tell this case from the previous one.", "web aceita, mas a resposta se perde. ana não tem como distinguir este caso do anterior."),
            lang.t("ana's timer expires, and it repeats the SYN.", "O temporizador de ana vence, e ela repete o SYN."),
            lang.t("web's own timer expires as well, and the SYN+ACK goes again. The repeated SYN only earns an ack: it is the same number, so it does **not** open a second connection.", "O temporizador de web também vence, e o SYN+ACK sai de novo. O SYN repetido só rende um ack: o número é o mesmo, então ele **não** abre outra conexão."),
            lang.t("ana sees its SYN confirmed and confirms web's.", "ana vê o próprio SYN confirmado e confirma o de web."),
            lang.t("Both sides open, with the numbers from the first attempt.", "Os dois lados abertos, com os números da primeira tentativa."),
        ]
        case .oldSYN: [
            lang.t("A SYN from a connection that died long ago is still wandering the network, with number 90.", "Um SYN de uma conexão que já morreu ainda vaga pela rede, com o número 90."),
            lang.t("ana opens a new connection with number 100. This SYN takes the slow path.", "ana abre uma conexão nova com o número 100. Este SYN pega o caminho lento."),
            lang.t("The old one arrives first. web cannot tell it is old: it answers 300 and confirms **91**.", "O velho chega antes. web não tem como saber que é velho: responde 300 e confirma o **91**."),
            lang.t("ana never sent 90. `ack 91` is not its number, so it answers **RST**. With only two messages, web would already consider this open.", "ana não mandou 90. O `ack 91` não é o número dela, então ela responde **RST**. Com só duas mensagens, web já daria isto por aberto."),
            lang.t("The RST undoes it, and web goes back to listening.", "O RST desfaz a abertura, e web volta a escutar."),
            lang.t("The real SYN arrives. web starts over with a new number, 400, and confirms 101.", "Chega o SYN de verdade. web recomeça com um número novo, 400, e confirma o 101."),
            lang.t("`ack 101` is what ana expected: ESTABLISHED.", "O `ack 101` é o que ana esperava: ESTABLISHED."),
            lang.t("The third message confirms 401, and only now does web open.", "A terceira mensagem confirma o 401, e só agora web abre."),
        ]
        }
    }
}

private extension Opening {
    @MainActor func script(clocked: Bool, _ lang: AppLanguage) -> (script: WireScript, stops: [Int]) {
        var script = WireScript(lanes: ["ana", "web"])
        script.clocked = clocked
        for (index, segment) in segments.enumerated() {
            let old = !clocked && index == 0
            let numbers = ["seq \(segment.seq)", segment.ack.map { "ack \($0)" }].compactMap(\.self).joined(separator: ", ")
            script.send(.init(from: segment.fromAna ? 0 : 1, to: segment.fromAna ? 1 : 0,
                              label: segment.flags + (segment.bytes > 0 ? ", \(segment.bytes) B" : old ? lang.t(", old", ", velho") : ""), detail: numbers,
                              tint: segment.again ? SegmentPalette.retransmit : old ? Theme.secondary : tint(segment), lost: segment.arrival == nil),
                        sent: segment.sent, arrival: segment.arrival ?? 0)
        }
        if let expired {
            let from = script.entries.firstIndex { $0.time == expired.from } ?? 0, to = script.entries.firstIndex { $0.time == expired.to } ?? 0
            script.waits = [.init(lane: 0, from: from, to: to, label: "RTO " + Numbers.ms(expired.to - expired.from, language: lang))]
        }
        return (script, moments.map { moment in script.entries.lastIndex { $0.time <= moment.time } ?? 0 })
    }

    @MainActor private func tint(_ segment: Segment) -> Color {
        switch segment.flags {
        case "RST": SegmentPalette.color(.rst)
        case _ where segment.flags.contains("SYN"): SegmentPalette.color(.syn)
        case _ where segment.bytes > 0: SegmentPalette.color(.data)
        case _ where segment.flags.contains("FIN"): SegmentPalette.color(.fin)
        default: SegmentPalette.color(.ack)
        }
    }
}

private struct HandshakeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = Opening.Case.normal

    var body: some View {
        let opening = Opening.of(chosen), drawn = opening.script(clocked: chosen != .oldSYN, lang)
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Case", "Caso"), selection: $chosen, options: Opening.Case.allCases.map { ($0, $0.name(lang)) })
            FigureSteps(notes: Opening.notes(chosen, lang), pace: .milliseconds(2600)) { step in
                let moment = opening.moments[step]
                WireDrawing(script: drawn.script, reached: drawn.stops[step], states: [moment.ana, moment.web], unit: 1.2, patience: 90, viewport: 310)
            }
            .id(chosen)
        }
    }
}

// MARK: cumulative-ack

private struct CumulativeAckFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    static let capacity = 4000
    /// The order in which the segments arrive; starts with the gap already open.
    @State private var order = [1, 2001]
    @State private var tapeWidth: CGFloat = 0

    private let segments = [1, 1001, 2001, 3001, 4001]

    var body: some View {
        let end = after(order), s = scale.figureScale
        VStack(spacing: 14) {
            FigureGuess(
                question: lang.t("Segments 1 and 2001 have arrived, and both acks said 1001. Segment 1001 arrives now. What does the ack say?",
                                 "Já chegaram os segmentos 1 e 2001, e os dois acks disseram 1001. Agora chega o 1001. O que diz o ack?"),
                options: ["ack 1001", "ack 2001", "ack 3001"], answer: 2,
                why: lang.t("3001. The hole closes, and what was being kept joins the stream at once. The ack is the next byte still missing, not the segment that has just arrived.",
                            "3001. O buraco se fecha, e o que estava guardado entra no fluxo de uma vez. O ack é o próximo byte que falta, e não o segmento que acabou de chegar."))
            VStack(spacing: 6) {
                FigureNote(lang.t("Click a segment to deliver it to web, in any order and as many times as you like.",
                                  "Clique num segmento para entregá-lo a web, na ordem que quiser e quantas vezes quiser."), lines: .center)
                HStack(spacing: 5) {
                    ForEach(segments, id: \.self) { seq in
                        Button { deliver(seq) } label: {
                            Text(verbatim: "\(seq)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                                .frame(minWidth: 34 * s)
                        }
                        .accessibilityLabel(lang.t("Deliver segment \(seq)", "Entregar o segmento \(seq)"))
                    }
                }
            }
            tape(end)
            FigureLegend(entries: [
                .init(lang.t("in the stream", "no fluxo"), SegmentPalette.color(.ack)),
                .init(lang.t("kept, out of order", "guardado, fora de ordem"), SegmentPalette.color(.syn)),
                .init(lang.t("missing", "falta"), Theme.tertiary, hollow: true),
            ])
            FigureReadout(entries: [
                .init("ack", "\(end.ack)", SegmentPalette.color(.ack)),
                .init(lang.t("window", "janela"), Numbers.integer(end.window, language: lang), SegmentPalette.color(.data)),
                .init(lang.t("kept", "guardados"), Numbers.integer(end.pending.reduce(0) { $0 + $1.count }, language: lang), SegmentPalette.color(.syn)),
            ])
            FigureNote(note, reserving: reserved, lines: .center)
            Button(lang.t("Start over", "Recomeçar")) { order = [] }.disabled(order.isEmpty).figureControls()
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: order)
    }

    private func deliver(_ seq: Int) { order.append(seq) }

    private func after(_ order: [Int]) -> ReceivingEnd {
        order.reduce(into: ReceivingEnd(capacity: Self.capacity)) { $0.absorb($1, length: 1000) }
    }

    private func tape(_ end: ReceivingEnd) -> some View {
        let s = scale.figureScale
        // The longest label has nine letters, and with large text the box doesn't grow by the same
        // factor: everyone's font shrinks together until it fits with room to spare.
        let full = 10.5 * min(scale, 1.35), fits = ((tapeWidth - 8) / 5 - 8) / (9 * 0.62)
        let size = tapeWidth > 0 ? max(Theme.minimumSize, min(full, fits)) : full
        return VStack(spacing: 4) {
            HStack(spacing: 2) {
                ForEach(segments, id: \.self) { seq in
                    let delivered = seq <= end.pushed, kept = end.pending.contains { $0.contains(seq) }, tint = delivered ? SegmentPalette.color(.ack) : SegmentPalette.color(.syn)
                    ZStack {
                        Swatch(tint: Theme.tertiary, hollow: true, radius: Theme.chipRadius)
                        if delivered || kept {
                            Swatch(tint: tint, radius: Theme.chipRadius)
                                .background(Theme.panel, in: .rect(cornerRadius: Theme.chipRadius))
                                .transition(.asymmetric(insertion: .offset(y: -46 * s).combined(with: .opacity), removal: .opacity))
                        }
                        Text(verbatim: "\(seq)–\(seq + 999)")
                            .font(.system(size: size, weight: .semibold, design: .monospaced))
                            .foregroundStyle(delivered || kept ? tint : Theme.secondary)
                            .minimumScaleFactor(0.9)
                            .lineLimit(1)
                    }
                    .frame(height: 34 * s)
                }
            }
            // Four of the five segments fit; the mark is the limit.
            GeometryReader { proxy in
                let x = proxy.size.width * 0.8
                Rectangle().fill(Theme.text).frame(width: 2, height: 46 * s).position(x: x, y: -15 * s)
                Text(lang.t("limit: \(lang.number(Self.capacity)) bytes", "limite: \(lang.number(Self.capacity)) bytes"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
                    .position(x: x - 4, y: 14 * s)
            }
            .frame(height: 22 * s)
        }
        .frame(maxWidth: 500 * s)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { tapeWidth = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The stream has bytes up to \(end.pushed); kept out of order: \(kept(end))", "O fluxo tem os bytes até \(end.pushed); guardado fora de ordem: \(kept(end))"))
    }

    private func kept(_ end: ReceivingEnd) -> String {
        end.pending.isEmpty ? lang.t("nothing", "nada") : end.pending.map { "\($0.lowerBound)–\($0.upperBound)" }.joined(separator: ", ")
    }

    private var note: String {
        guard let seq = order.last else { return reserved[0] }
        let before = after(order.dropLast()), now = after(order)
        if seq > before.limit { return reserved[1] }
        if before == now { return lang.t("web already had \(seq). A repeat harms nothing: it says **ack \(now.ack)** once more.", "web já tinha o \(seq). Um repetido não estraga nada: ela só diz **ack \(now.ack)** mais uma vez.") }
        if now.pushed == before.pushed {
            return lang.t("\(seq) is kept, but the ack stays at **\(now.ack)**: that byte is still missing. What is kept does not change the window either.",
                          "O \(seq) fica guardado, mas o ack continua em **\(now.ack)**: esse byte ainda falta. O que está guardado também não muda a janela.")
        }
        let jump = now.pushed - before.pushed
        return jump > 1000
            ? lang.t("The hole closes and \(lang.many(jump, "byte enters", "bytes enter", "byte entra", "bytes entram")) the stream at once. The ack **jumps** from \(before.ack) to \(now.ack).",
                     "O buraco se fecha e \(lang.many(jump, "byte enters", "bytes enter", "byte entra", "bytes entram")) no fluxo de uma vez. O ack **pula** de \(before.ack) para \(now.ack).")
            : lang.t("\(seq) was exactly what was missing. It enters the stream, the ack goes to **\(now.ack)**, and the window shrinks because nobody has read it yet.",
                     "O \(seq) era justamente o que faltava. Ele entra no fluxo, o ack vai a **\(now.ack)**, e a janela encolhe porque ninguém leu ainda.")
    }

    /// The tallest notes, so the button doesn't move down.
    private var reserved: [String] {
        [
            lang.t("Nothing has arrived. After the SYN, the next byte missing is 1.", "Nada chegou. Depois do SYN, o próximo byte que falta é o 1."),
            lang.t("4001 starts past the limit: there is nowhere to keep it, and web drops it. The ack only repeats what it was.",
                   "O 4001 começa depois do limite: não há onde guardar, e web o descarta. O ack só repete o que já era."),
            lang.t("2001 is kept, but the ack stays at **1001**: that byte is still missing. What is kept does not change the window either.",
                   "O 2001 fica guardado, mas o ack continua em **1001**: esse byte ainda falta. O que está guardado também não muda a janela."),
        ]
    }
}

// MARK: seqno-wrap

/// The 32-bit numbers on a ring, with ana's start shortly before zero, and `unwrap`'s choice on a line.
private struct WrapFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0

    var body: some View {
        let ring = SequenceRing.natural.width * scale.figureScale
        VStack(spacing: 20) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width >= ring + 380 * scale.figureScale {
                HStack(spacing: 20) {
                    SequenceRing().frame(width: ring)
                    table
                }
            } else {
                VStack(spacing: 16) {
                    SequenceRing()
                    table
                }
            }
            LapChooser()
        }
    }

    private var table: some View {
        FigureTable(
            header: [lang.t("Absolute", "Absoluto"), lang.t("Wire seqno", "Seqno no fio"), lang.t("What it is", "O que é")],
            rows: [
                row(0, "SYN"),
                row(1, lang.t("first data byte", "primeiro byte de dados")),
                row(499, lang.t("last before the wrap", "último antes da volta")),
                row(500, lang.t("back to zero", "de volta ao zero")),
                row(1001, lang.t("second segment starts", "começa o 2º segmento")),
                row(2001, lang.t("third segment starts", "começa o 3º segmento")),
            ],
            mono: [0, 1], trailing: [0, 1]
        )
    }

    private func row(_ absolute: Int, _ note: String) -> [String] { ["\(absolute)", "\(Lap.wire(absolute))", note] }
}

/// ana's stream in laps of 2³².
nonisolated enum Lap {
    static let anaISN: UInt32 = 4_294_966_796
    static let seqno: UInt32 = 501

    static func wire(_ absolute: Int) -> UInt32 { SequenceNumbers.wrap(absolute, isn: anaISN) }

    /// The lap `unwrap` chooses for `seqno 501` with the checkpoint `laps` laps from the start.
    static func chosen(checkpoint laps: Double) -> Int {
        SequenceNumbers.unwrap(seqno, isn: anaISN, checkpoint: Int(laps * Double(SequenceNumbers.lap))) / SequenceNumbers.lap
    }
}

/// The line of absolute numbers, to scale: the same `seqno 501` once in each lap, and the
/// checkpoint that can be dragged.
private struct LapChooser: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var checkpoint = 0.3
    private let laps = 2.6
    /// From there on the closest candidate is lap 3's, which doesn't fit on the line.
    private let last = 2.49

    var body: some View {
        let s = scale.figureScale, chosen = Lap.chosen(checkpoint: checkpoint)
        VStack(spacing: 10) {
            FigureTitle(lang.t("seqno 501: which lap?", "seqno 501: de qual volta?"))
            GeometryReader { proxy in
                let left = 26 * s, unit = (proxy.size.width - left * 2) / laps, y = 46 * s
                ZStack {
                    ForEach(0..<3, id: \.self) { lap in
                        let from = max(Double(lap) - 0.5, 0), to = min(Double(lap) + 0.5, laps)
                        Rectangle().fill(accent.opacity(lap == chosen ? 0.28 : 0.07))
                            .frame(width: unit * (to - from) - 2, height: 20 * s)
                            .position(x: left + unit * (from + to) / 2, y: y)
                        Text(verbatim: ["1001", "1001 + 2³²", "1001 + 2·2³²"][lap])
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                            .foregroundStyle(lap == chosen ? accent : Theme.secondary)
                            .fixedSize()
                            .position(x: min(max(left + unit * Double(lap), 20 * s), proxy.size.width - 44 * s), y: y - 35 * s)
                        Circle().fill(lap == chosen ? accent : Theme.tertiary).frame(width: 11 * s, height: 11 * s)
                            .position(x: left + unit * Double(lap), y: y - 18 * s)
                        Rectangle().fill(lap == chosen ? accent : Theme.tertiary).frame(width: 2, height: 24 * s)
                            .position(x: left + unit * Double(lap), y: y)
                    }
                    Path { path in
                        path.move(to: CGPoint(x: left + unit * Double(chosen), y: y))
                        path.addLine(to: CGPoint(x: left + unit * checkpoint, y: y))
                    }
                    .stroke(Theme.text, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                    VStack(spacing: 2) {
                        Circle().fill(Theme.text).stroke(Theme.panel, lineWidth: 2).frame(width: 16 * s, height: 16 * s)
                        Text(lang.t("checkpoint", "referência"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.text).fixedSize()
                    }
                    .position(x: left + unit * checkpoint, y: y + 8 * s)
                }
                .contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    checkpoint = min(max((value.location.x - left) / unit, 0), last)
                })
                .animation(still ? nil : .smooth(duration: 0.25), value: chosen)
            }
            .frame(height: 76 * s)
            FigureNote(note(chosen), reserving: (0..<3).map(note), lines: .center)
        }
        .frame(maxWidth: 560 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Checkpoint for seqno 501", "Referência para o seqno 501"))
        .accessibilityValue(MarkdownText.plain(note(chosen)))
        .accessibilityAdjustableAction { direction in
            checkpoint = min(max(checkpoint + (direction == .increment ? 0.1 : -0.1), 0), last)
        }
    }

    private func note(_ lap: Int) -> String {
        let far = abs(checkpoint - Double(lap)).formatted(.number.precision(.fractionLength(2)).locale(lang.locale))
        return lang.t("The closest candidate is in lap \(lap), **\(far) laps** away. The switch happens half a lap away, 2³¹ numbers.",
                      "O candidato mais perto está na volta \(lap), a **\(far) volta** de distância. A troca acontece a meia volta, 2³¹ números.")
    }
}

private struct SequenceRing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    static let natural = CGSize(width: 326, height: 210)

    /// The angle spreads the points so they can be read: to scale, all six would fall in the same place.
    private let points: [(absolute: Int, degrees: Double)] = [(0, -80), (1, -56), (499, -20), (500, 20), (1001, 56), (2001, 90)]

    var body: some View {
        FitDiagram(natural: Self.natural, upTo: scale.figureScale) { zoom in
            let radius = 78 * zoom
            let center = CGPoint(x: Self.natural.width / 2 * zoom, y: 112 * zoom)
            ZStack {
                arc(from: 90, to: 280, radius, center).stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 2, dash: [3, 5]))
                arc(from: -80, to: 0, radius, center).stroke(TokenPalette.number, lineWidth: 5 * zoom)
                arc(from: 0, to: 90, radius, center).stroke(accent, lineWidth: 5 * zoom)
                Theme.text.frame(width: 2, height: 20 * zoom).position(place(0, radius, center))
                VStack(spacing: 2) {
                    Text("2³²").font(.system(size: 22 * zoom, weight: .bold))
                    Text(lang.t("numbers in\none lap", "números em\numa volta"))
                        .font(.system(size: 12 * zoom))
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                    Image(systemName: "arrow.clockwise").font(.system(size: 13 * zoom, weight: .semibold)).foregroundStyle(Theme.secondary)
                }
                .position(center)
                ForEach(points, id: \.absolute) { point in
                    let before = point.degrees < 0
                    let dot = place(point.degrees, radius, center)
                    Circle().fill(before ? TokenPalette.number : accent)
                        .stroke(Theme.panel, lineWidth: 2)
                        .frame(width: 13 * zoom, height: 13 * zoom)
                        .position(dot)
                    Text(verbatim: "\(Lap.wire(point.absolute))")
                        .font(.system(size: 11.5 * zoom, weight: .semibold, design: .monospaced))
                        .foregroundStyle(before ? TokenPalette.number : accent)
                        .frame(width: 80 * zoom, alignment: before ? .trailing : .leading)
                        .position(x: dot.x + (before ? -50 : 50) * zoom, y: dot.y - (abs(point.degrees) < 40 ? 6 : 0) * zoom)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t(
            "A ring of 2³² numbers. The seqno climbs from \(Lap.wire(0)) to \(Lap.wire(499)), crosses the top to 0, and goes on to 501 and 1501.",
            "Um anel de 2³² números. O seqno sobe de \(Lap.wire(0)) a \(Lap.wire(499)), passa pelo alto para o 0 e segue até 501 e 1501."
        ))
    }

    /// Zero degrees is the top of the ring, and the angle grows clockwise.
    private func place(_ degrees: Double, _ radius: CGFloat, _ center: CGPoint) -> CGPoint {
        let angle = (degrees - 90) * .pi / 180
        return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    private func arc(from: Double, to: Double, _ radius: CGFloat, _ center: CGPoint) -> Path {
        Path { $0.addArc(center: center, radius: radius, startAngle: .degrees(from - 90), endAngle: .degrees(to - 90), clockwise: false) }
    }
}
