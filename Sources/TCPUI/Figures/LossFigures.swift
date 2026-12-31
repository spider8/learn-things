import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

enum LossFigures: String, FigureGroup {
    case lossRecovery = "loss-recovery"
    case backoff = "rto-backoff"

    var body: some View {
        switch self {
        case .lossRecovery: LossRecoveryFigure()
        case .backoff: BackoffFigure()
        }
    }
}

/// The sends of an unanswered SYN: each wait is double the previous one.
struct BackoffStep: Equatable {
    let time: Int
    let rto: Int

    static func schedule(from start: Int, rto: Int, count: Int) -> [BackoffStep] {
        var time = start
        return (0..<count).map { i in
            defer { time += rto << i }
            return BackoffStep(time: time, rto: rto << i)
        }
    }

    /// The last one hasn't left yet when the scenario ends.
    static let routing = schedule(from: 50, rto: 1000, count: 4)
    /// Seconds from the first send to giving up, the ninth time the timer expires.
    static let givesUp = 511
}

// MARK: loss-recovery

nonisolated extension LossFigures {
    enum Loss: CaseIterable, Hashable {
        case none, first, second, two, last, ack

        var segments: Set<Int> {
            switch self {
            case .none, .ack: []
            case .first: [1]
            case .second: [1001]
            case .two: [1001, 3001]
            case .last: [6001]
            }
        }

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .none: lang.t("nothing", "nada")
            case .first: "1"
            case .second: "1001"
            case .two: lang.t("1001 and 3001", "1001 e 3001")
            case .last: lang.t("6001, the last", "6001, o último")
            case .ack: lang.t("ack 1001 only", "só o ack 1001")
            }
        }
    }

    static func recovery(_ loss: Loss, _ recovery: Exchange.Recovery) -> Exchange.Setup {
        var setup = Exchange.Setup()
        setup.lost = loss.segments
        setup.lostAcks = loss == .ack ? [1001] : []
        setup.recovery = recovery
        return setup
    }
}

private extension Exchange.Recovery {
    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .timeout: lang.t("timer only", "só o temporizador")
        case .duplicates: lang.t("3 duplicate acks", "3 acks repetidos")
        case .sack: lang.t("with SACK", "com SACK")
        }
    }
}

private struct LossRecoveryFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var loss = LossFigures.Loss.second
    @State private var recovery = Exchange.Recovery.timeout

    var body: some View {
        let exchange = Exchange(LossFigures.recovery(loss, recovery)), beats = exchange.beats(), script = WireScript(exchange, lang: lang)
        VStack(spacing: 16) {
            FigureGuess(
                question: lang.t("Seven segments leave, 2 ms apart, on a 42 ms round trip. Segment 1001 is lost, and this course's sender only has the timer. When is everything acknowledged?",
                                 "Sete segmentos saem, de 2 em 2 ms, numa ida e volta de 42 ms. O 1001 se perde, e o emissor deste curso só tem o temporizador. Quando tudo está confirmado?"),
                options: [54, 92, 1084].map { Numbers.ms($0, language: lang) }, answer: 2,
                why: lang.t("1,084 ms. Without a loss it would be 54. The five repeated acks that arrive meanwhile change nothing for a sender that only watches the clock: it waits the whole RTO. 92 is what a sender that counts them gets.",
                            "1.084 ms. Sem perda seriam 54. Os cinco acks repetidos que chegam nesse meio-tempo não mudam nada para quem só olha o relógio: ele espera o RTO inteiro. 92 é o que consegue quem conta esses acks."))
            FlowLayout(spacing: 14) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("lost", "perdeu-se"))
                    FigurePicker(label: lang.t("What is lost", "O que se perde"), selection: $loss, options: LossFigures.Loss.allCases.map { ($0, $0.name(lang)) })
                }
                HStack(spacing: 8) {
                    FigureNote(lang.t("the sender uses", "o emissor usa"))
                    FigurePicker(label: lang.t("How the sender finds out", "Como o emissor descobre"), selection: $recovery, options: Exchange.Recovery.allCases.map { ($0, $0.name(lang)) })
                }
            }
            FigureSteps(notes: ExchangeStory(exchange, beats: beats, lang: lang).notes, pace: .milliseconds(1300)) { step in
                let moment = exchange.moments[beats[step]]
                VStack(spacing: 12) {
                    StreamTape(bytes: exchange.setup.bytes, moment: moment, framed: false)
                    FigureReadout(entries: [
                        .init(lang.t("duplicate acks", "acks repetidos"), "\(moment.repeats)", SegmentPalette.color(.ack)),
                        .init(lang.t("timer expires at", "temporizador vence em"), moment.deadline.map { Numbers.ms($0, language: lang) } ?? lang.t("stopped", "parado"), SegmentPalette.retransmit),
                    ])
                    WireDrawing(script: script, reached: beats[step], viewport: 270)
                }
            }
            .id([AnyHashable(loss), AnyHashable(recovery)])
            Totals(loss: loss, chosen: recovery)
        }
    }
}

/// The time until the last ack with each strategy, on the same scale.
private struct Totals: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let loss: LossFigures.Loss
    let chosen: Exchange.Recovery

    var body: some View {
        let ends = Exchange.Recovery.allCases.map { Exchange(LossFigures.recovery(loss, $0)).end }, longest = CGFloat(ends.max() ?? 1), s = scale.figureScale
        VStack(alignment: .leading, spacing: 6) {
            FigureTitle(lang.t("Until the last ack, to scale", "Até o último ack, em escala"))
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                ForEach(Array(zip(Exchange.Recovery.allCases, ends)), id: \.0) { recovery, end in
                    let on = recovery == chosen
                    GridRow {
                        FigureNote(recovery.name(lang), color: on ? Theme.text : Theme.secondary)
                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(SegmentPalette.retransmit.opacity(on ? 0.85 : 0.35))
                                .frame(width: max(proxy.size.width * CGFloat(end) / longest, 3))
                        }
                        .frame(height: 12 * s)
                        FigureNote("**\(Numbers.ms(end, language: lang))**", color: on ? Theme.text : Theme.secondary)
                            .gridColumnAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: 520 * s)
    }
}

// MARK: rto-backoff

/// Time going down, to scale: the distance between two sends is the RTO, and it doubles.
private struct BackoffFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let steps = BackoffStep.routing

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 10) {
            FigureTitle(lang.t("ana's SYN to 8.8.8.8", "O SYN de ana para 8.8.8.8"))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(steps.indices, id: \.self) { i in
                    let last = i == steps.count - 1
                    send(steps[i], again: i > 0, pending: last)
                        .frame(height: 24 * s)
                    if !last { wait(steps[i].rto) }
                }
                ending
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func send(_ step: BackoffStep, again: Bool, pending: Bool) -> some View {
        let tint = pending ? Theme.secondary : again ? SegmentPalette.retransmit : SegmentPalette.color(.syn)
        return HStack(spacing: 10) {
            clock(Numbers.ms(step.time, language: lang))
            Circle().strokeBorder(tint, style: StrokeStyle(lineWidth: 2, dash: pending ? [3, 2] : []))
                .background(tint.opacity(pending ? 0 : 0.5), in: .circle)
                .frame(width: dot, height: dot)
            FigureTitle(again ? lang.t("SYN again", "SYN de novo") : "SYN", color: tint)
            if !pending {
                FigureArrow()
                FigureNote(lang.t("no answer", "sem resposta"))
            }
        }
    }

    private func wait(_ rto: Int) -> some View {
        HStack(spacing: 10) {
            clock("")
            Rectangle().fill(SegmentPalette.retransmit.opacity(0.45)).frame(width: 3).frame(width: dot)
            FigureNote("RTO **\(rto / 1000) s**")
        }
        .frame(height: (46 * CGFloat(rto) / 1000 - 24) * scale.figureScale)
    }

    /// Off scale, and therefore dotted.
    private var ending: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                clock("")
                Line().stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
                    .frame(width: dot)
                VStack(alignment: .leading, spacing: 3) {
                    FigureNote(lang.t("after the scenario ends", "depois do fim do cenário"))
                    FigureNote("8, 16, 32, 64, 128, 256 s")
                }
                .padding(.bottom, 5)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                clock("\(BackoffStep.givesUp) s")
                Image(systemName: "xmark").font(.system(size: dot * 0.85, weight: .bold)).foregroundStyle(SegmentPalette.lost).frame(width: dot)
                FigureTitle(lang.t("gives up", "desiste"), color: SegmentPalette.lost)
            }
            HStack(spacing: 10) {
                clock("")
                Color.clear.frame(width: dot, height: 1)
                FigureNote(lang.t("more than 8 repeats in a row", "mais de 8 repetições seguidas"))
            }
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY + 3)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 3)) }
        }
    }

    private var dot: CGFloat { 13 * scale.figureScale }

    private func clock(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .frame(width: 62 * scale.figureScale, alignment: .trailing)
    }

    private var spoken: String {
        steps.map { step in
            let pending = step == steps.last
            let time = Numbers.ms(step.time, language: lang)
            return pending
                ? lang.t("\(time), the next SYN, after the scenario ends", "\(time), o próximo SYN, depois do fim do cenário")
                : lang.t("\(time), SYN to 8.8.8.8, no answer, waits \(step.rto / 1000) s", "\(time), SYN para 8.8.8.8, sem resposta, espera \(step.rto / 1000) s")
        }.joined(separator: "; ") + lang.t("; gives up after \(BackoffStep.givesUp) s", "; desiste depois de \(BackoffStep.givesUp) s")
    }
}
