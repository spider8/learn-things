import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum LossFigures: String, FigureGroup {
    case windowFills = "window-fills"
    case lossRecovery = "loss-recovery"
    case backoff = "rto-backoff"
    case windowProbe = "window-probe"

    var body: some View {
        switch self {
        case .windowFills: WindowFillsFigure()
        case .lossRecovery: LossRecoveryFigure()
        case .backoff: BackoffFigure()
        case .windowProbe: WindowProbeFigure()
        }
    }
}

/// Um momento da conversa entre ana e web, com os números relativos ao ISN.
struct WireStep {
    enum Message: Equatable {
        case synack(window: Int)
        case bytes(ClosedRange<Int>, fin: Bool = false)
        case ack(Int, window: Int?)
        /// A aplicação de web tira bytes da fila de entrada.
        case read(Int)
    }

    /// Em milissegundos: quando a mensagem sai, ou quando o ack chega se `arriving`.
    let time: Int
    let message: Message
    var arriving = false
    var lost = false
    var retransmit = false

    static let windowFills = [
        WireStep(time: 63, message: .synack(window: 2000)),
        WireStep(time: 84, message: .bytes(1...1000)),
        WireStep(time: 84, message: .bytes(1001...2000)),
        WireStep(time: 105, message: .ack(1001, window: 1000)),
        WireStep(time: 105, message: .ack(2001, window: 0)),
    ]

    static let lossRecovery = [
        WireStep(time: 84, message: .bytes(1...1000)),
        WireStep(time: 84, message: .bytes(1001...2000), lost: true),
        WireStep(time: 84, message: .bytes(2001...3000, fin: true)),
        WireStep(time: 126, message: .ack(1001, window: nil), arriving: true),
        WireStep(time: 126, message: .ack(1001, window: nil), arriving: true),
        WireStep(time: 1126, message: .bytes(1001...2000), retransmit: true),
        WireStep(time: 1168, message: .ack(3002, window: nil), arriving: true),
    ]

    static let windowProbe = [
        WireStep(time: 105, message: .read(500)),
        WireStep(time: 126, message: .bytes(2001...2001)),
        WireStep(time: 147, message: .ack(2002, window: 499)),
        WireStep(time: 168, message: .bytes(2002...2500)),
        WireStep(time: 189, message: .ack(2501, window: 0)),
        WireStep(time: 210, message: .bytes(2501...2501)),
        WireStep(time: 231, message: .ack(2501, window: 0)),
        WireStep(time: 355, message: .read(500)),
        WireStep(time: 1210, message: .bytes(2501...2501), retransmit: true),
        WireStep(time: 1231, message: .ack(2502, window: 1999)),
    ]
    /// As outras leituras de 500 bytes antes da sonda de 1.210 ms.
    static let laterReads = [605, 855, 1105]
    /// O silêncio da sondagem vai do último ack que chega a ana até a sonda repetida.
    static let probeSilence = 252...1210
}

/// Os envios de um SYN sem resposta: cada espera é o dobro da anterior.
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

    /// O último ainda não saiu quando o cenário acaba.
    static let routing = schedule(from: 50, rto: 1000, count: 4)
}

/// A conversa em raias; `details` diz o que cada passo muda.
private struct WireLanes: View {
    @Environment(\.appLanguage) private var lang
    let steps: [WireStep]
    var details: [Int: String] = [:]

    var body: some View {
        LaneDiagram(lanes: ["ana", "web"], events: steps.indices.map(event))
    }

    private func event(_ i: Int) -> LaneEvent {
        let step = steps[i]
        let time = Numbers.ms(step.time, language: lang)
        let tint = step.lost ? SegmentPalette.lost : step.retransmit ? SegmentPalette.retransmit : nil
        switch step.message {
        case .synack(let window):
            return .message(i, time: time, from: 1, to: 0, lang.t("SYN+ACK, window \(window)", "SYN+ACK, janela \(window)"),
                            detail: details[i], tint: SegmentPalette.color(.syn))
        case .bytes(let range, let fin):
            let title = range.count == 1
                ? "byte \(range.lowerBound)"
                : lang.t("bytes \(range.lowerBound) to \(range.upperBound)", "bytes \(range.lowerBound) a \(range.upperBound)")
            return .message(i, time: time, from: 0, to: 1, title + (fin ? " + FIN" : ""),
                            detail: details[i], tint: tint ?? SegmentPalette.color(.data), lost: step.lost)
        case .ack(let number, let window):
            let suffix = window.map { lang.t(", window \($0)", ", janela \($0)") } ?? ""
            return .message(i, time: time, from: 1, to: 0, "ack \(number)" + suffix,
                            detail: details[i], tint: SegmentPalette.color(.ack))
        case .read(let count):
            return .note(i, time: time, at: 1, lang.t("app reads \(count)", "aplicação lê \(count)"), detail: details[i], tint: Theme.text)
        }
    }
}

private struct WindowFillsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(spacing: 18) {
            WireLanes(steps: WireStep.windowFills, details: [
                4: lang.t("nothing else fits", "não cabe mais nada"),
            ])
            VStack(spacing: 8) {
                FigureTitle(lang.t("ana's 6,000 bytes at 84 ms", "Os 6.000 bytes de ana em 84 ms"))
                RegionBar([
                    Region(lang.t("in flight", "em voo"), detail: lang.t("fill the window of 2,000", "enchem a janela de 2.000"),
                           range: "1–2000", weight: 2, tint: SegmentPalette.color(.data)),
                    Region(lang.t("waiting", "esperando"), detail: lang.t("outside the window, cannot leave yet", "fora da janela, ainda não podem sair"),
                           range: "2001–6000", weight: 4, empty: true),
                ])
            }
        }
    }
}

private struct LossRecoveryFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(spacing: 18) {
            WireLanes(steps: WireStep.lossRecovery, details: [
                1: lang.t("dropped on the wan at 95 ms", "perde-se na wan em 95 ms"),
                3: lang.t("segment 1 leaves the queue, timer restarts", "o segmento 1 sai da lista, temporizador do zero"),
                4: lang.t("repeated: only the window is read", "repetido: só a janela é lida"),
                5: lang.t("the timer expired: retransmission", "o temporizador venceu: retransmissão"),
                6: lang.t("queue empty, timer stopped", "lista vazia, temporizador parado"),
            ])
            SilenceBar(start: 84, silence: 126...1126, end: 1168,
                       label: lang.t("ana waits for the RTO", "ana espera o RTO"))
        }
    }
}

private struct WindowProbeFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let later = WireStep.laterReads.map { Numbers.integer($0, language: lang) }
        VStack(spacing: 18) {
            WireLanes(steps: WireStep.windowProbe, details: [
                1: lang.t("probe", "sonda"),
                2: lang.t("the probe fit", "a sonda coube"),
                3: lang.t("the 499 that fit", "os 499 que cabem"),
                5: lang.t("probe", "sonda"),
                6: lang.t("it did not fit: web drops it", "não coube: web descarta"),
                7: lang.t("space opens, but web says nothing; 500 more at \(later[0]), \(later[1]), and \(later[2]) ms",
                          "abre espaço, mas web não avisa; mais 500 em \(later[0]), \(later[1]) e \(later[2]) ms"),
                8: lang.t("the same probe, one RTO later", "a mesma sonda, um RTO depois"),
                9: lang.t("now it fit", "agora coube"),
            ])
            SilenceBar(start: 126, silence: WireStep.probeSilence, end: 1252,
                       label: lang.t("ana hears nothing", "ana não ouve nada"))
        }
    }
}

/// O mesmo trecho de tempo em escala: quanto dele é conversa e quanto é espera.
private struct SilenceBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let start: Int
    let silence: ClosedRange<Int>
    let end: Int
    let label: String

    var body: some View {
        let quiet = silence.upperBound - silence.lowerBound
        let before = silence.lowerBound - start, after = end - silence.upperBound
        VStack(spacing: 6) {
            FigureTitle(lang.t("The same time, to scale", "O mesmo tempo, em escala"))
            GeometryReader { proxy in
                let unit = (proxy.size.width - 6) / CGFloat(end - start)
                HStack(spacing: 3) {
                    block(SegmentPalette.color(.data)).frame(width: unit * CGFloat(before))
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(SegmentPalette.retransmit.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        .overlay {
                            FigureNote("\(label): **\(Numbers.ms(quiet, language: lang))**", color: Theme.text)
                                .padding(.horizontal, 6)
                        }
                    block(SegmentPalette.color(.data)).frame(width: unit * CGFloat(after))
                }
            }
            .frame(height: 34 * scale.figureScale)
            HStack {
                FigureNote(lang.t("\(before) ms talking", "\(before) ms de conversa"))
                Spacer()
                FigureNote(lang.t("\(after) ms talking", "\(after) ms de conversa"))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("To scale: \(before) ms of exchange, \(label) for \(quiet) ms, \(after) ms of exchange",
                                   "Em escala: \(before) ms de troca, \(label) por \(quiet) ms, \(after) ms de troca"))
    }

    private func block(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color.opacity(0.75))
    }
}

/// O tempo para baixo, em escala: a distância entre dois envios é o RTO, e dobra.
private struct BackoffFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let steps = BackoffStep.routing

    var body: some View {
        let s = scale.figureScale
        VStack(alignment: .leading, spacing: 0) {
            FigureTitle("ana → 8.8.8.8", mono: true).padding(.bottom, 10)
            ForEach(steps.indices, id: \.self) { i in
                let last = i == steps.count - 1
                send(steps[i], again: i > 0, pending: last)
                    .frame(height: 24 * s)
                if !last { wait(steps[i].rto) }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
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
            if pending {
                FigureNote(lang.t("after the scenario ends", "depois do fim do cenário"))
            } else {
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
        }.joined(separator: "; ")
    }
}
