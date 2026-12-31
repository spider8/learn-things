import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The window: how much can be in flight, and who says how much fits.
enum WindowFigures: String, FigureGroup {
    case sliding = "sliding-window"
    case fills = "window-fills"

    var body: some View {
        switch self {
        case .sliding: SlidingWindowFigure()
        case .fills: WindowFillsFigure()
        }
    }
}

// MARK: sliding-window

nonisolated extension WindowFigures {
    /// ana's link sends one 1,000-byte segment per millisecond.
    static func sliding(window: Int, roundTrip: Int, lost: Set<Int> = []) -> Exchange.Setup {
        var setup = Exchange.Setup()
        setup.bytes = 10_000
        setup.pace = 1
        setup.delay = roundTrip / 2
        setup.capacity = window
        setup.lost = lost
        return setup
    }

    /// Bytes per millisecond, which is the same as kB per second.
    static func ceiling(window: Int, roundTrip: Int) -> Double { Double(window) / Double(roundTrip) }
}

private struct SlidingWindowFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var window = 4000.0
    @State private var roundTrip = 42.0
    @State private var lost: Set<Int> = []

    var body: some View {
        let exchange = Exchange(WindowFigures.sliding(window: Int(window), roundTrip: Int(roundTrip), lost: lost))
        let beats = exchange.beats(pausing: true), script = WireScript(exchange, lang: lang)
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                FigureDial(label: lang.t("Window", "Janela"), value: $window, range: 1000...10_000, step: 1000, text: "\(Numbers.integer(Int(window), language: lang)) bytes")
                FigureDial(label: "RTT", value: $roundTrip, range: 10...200, step: 2, text: Numbers.ms(Int(roundTrip), language: lang))
            }
            Pipe(window: Int(window), roundTrip: Int(roundTrip))
            FigureSteps(notes: ExchangeStory(exchange, beats: beats, lang: lang).notes, pace: .milliseconds(1100)) { step in
                let index = beats[step], moment = exchange.moments[index]
                VStack(spacing: 12) {
                    StreamTape(bytes: 10_000, moment: moment, losable: losable(exchange, index), lost: lost) { start in
                        lost.formSymmetricDifference([start])
                    }
                    FigureLegend(entries: StreamTape.Role.allCases.map { .init($0.name(lang), $0.tint, hollow: $0.hollow) })
                    WireDrawing(script: script, reached: index, viewport: 230)
                }
            }
            .id([window, roundTrip])
            FigureNote(lang.t("Click a block in flight to lose it.", "Clique num bloco em voo para perdê-lo."), lines: .center)
        }
        .onChange(of: window) { lost = [] }
        .onChange(of: roundTrip) { lost = [] }
    }

    /// Only what is still on the wire can be lost: that way what has been seen doesn't change.
    private func losable(_ exchange: Exchange, _ index: Int) -> Set<Int> {
        var flying: Set<Int> = []
        for moment in exchange.moments[...index] {
            switch moment.happening {
            case .departs(let id) where exchange.packets[id].outbound && !exchange.packets[id].retransmit: flying.insert(exchange.packets[id].seq)
            case .arrives(let id): flying.remove(exchange.packets[id].seq)
            default: break
            }
        }
        return flying
    }
}

/// How much of the link the window manages to fill.
private struct Pipe: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let window: Int
    let roundTrip: Int

    var body: some View {
        let rate = WindowFigures.ceiling(window: window, roundTrip: roundTrip), share = min(rate / 1000, 1)
        VStack(spacing: 6) {
            FigureNote(lang.t("throughput ≤ window ÷ RTT = \(Numbers.integer(window, language: lang)) bytes ÷ \(roundTrip) ms = **\(number(rate)) kB/s**",
                              "vazão ≤ janela ÷ RTT = \(Numbers.integer(window, language: lang)) bytes ÷ \(roundTrip) ms = **\(number(rate)) kB/s**"), color: Theme.text, lines: .center)
            GeometryReader { proxy in
                Swatch(tint: Theme.tertiary, hollow: true, radius: 5)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(SegmentPalette.color(.data).opacity(0.75))
                    .frame(width: max(proxy.size.width * share, 3))
            }
            .frame(maxWidth: 420)
            .frame(height: 12 * scale.figureScale)
            FigureNote(lang.t("ana's link carries 1,000 kB/s: this window uses \(number(share * 100))% of it", "o enlace de ana leva 1.000 kB/s: esta janela usa \(number(share * 100))% dele"), lines: .center)
        }
        .accessibilityElement(children: .combine)
    }

    private func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...1)).locale(lang.locale)) }
}

// MARK: window-fills

private struct WindowFillsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var capacity = 2000
    @State private var every = 250
    @State private var announces = false
    @State private var probes = true

    var body: some View {
        let exchange = Exchange(setup), beats = exchange.beats(splitting: true), script = WireScript(exchange, windows: true, lang: lang)
        VStack(spacing: 16) {
            controls
            FigureSteps(notes: notes(exchange, beats), pace: .milliseconds(1300)) { step in
                VStack(spacing: 14) {
                    Tank(exchange: exchange, moment: exchange.moments[beats[step]])
                    WireDrawing(script: script, reached: beats[step], viewport: 260)
                }
            }
            .id([capacity, every, announces ? 1 : 0, probes ? 1 : 0])
            Silence(exchange: exchange)
        }
    }

    private var setup: Exchange.Setup {
        var setup = Exchange.Setup.fullWindow
        setup.capacity = capacity
        setup.reader = .slow(chunk: 500, every: every)
        setup.announces = announces
        setup.probes = probes
        return setup
    }

    private func notes(_ exchange: Exchange, _ beats: [Int]) -> [String] {
        var notes = ExchangeStory(exchange, beats: beats, lang: lang).notes
        if exchange.stuck {
            notes[notes.count - 1] = lang.t("web has room and says nothing; ana has bytes and asks nothing. Both wait **forever**.",
                                            "web tem espaço e não avisa; ana tem bytes e não pergunta. As duas esperam **para sempre**.")
        }
        return notes
    }

    private var row: CGFloat { 24 * scale.figureScale }

    private var controls: some View {
        FlowLayout(spacing: 14) {
            HStack(spacing: 8) {
                FigureNote(lang.t("queue", "fila"))
                FigurePicker(label: lang.t("Queue size", "Tamanho da fila"), selection: $capacity, options: [1000, 2000, 4000].map { ($0, Numbers.integer($0, language: lang)) })
            }
            .frame(height: row)
            HStack(spacing: 8) {
                FigureNote(lang.t("reads 500 every", "lê 500 a cada"))
                FigurePicker(label: lang.t("Reading pace", "Ritmo da leitura"), selection: $every, options: [100, 250, 500].map { ($0, Numbers.ms($0, language: lang)) })
            }
            .frame(height: row)
            Toggle(lang.t("web announces a read", "web avisa quando lê"), isOn: $announces).frame(height: row)
            Toggle(lang.t("ana probes", "ana sonda"), isOn: $probes).frame(height: row)
        }
        .toggleStyle(.checkbox)
        .figureControls()
    }
}

/// web's incoming queue to scale, with what each side thinks of it.
private struct Tank: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let exchange: Exchange
    let moment: Exchange.Moment

    var body: some View {
        let s = scale.figureScale, capacity = exchange.setup.capacity, unread = moment.pushed - moment.popped
        VStack(spacing: 8) {
            row(lang.t("web's queue", "fila de web")) {
                GeometryReader { proxy in
                    Swatch(tint: Theme.tertiary, hollow: true, radius: 5)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(SegmentPalette.color(.data).opacity(0.7))
                        .frame(width: proxy.size.width * CGFloat(unread) / CGFloat(capacity))
                }
                .frame(height: 22 * s)
            }
            FigureReadout(entries: [
                .init(lang.t("free in web", "livre em web"), Numbers.integer(capacity - unread, language: lang), SegmentPalette.color(.ack)),
                .init(lang.t("window ana knows", "janela que ana sabe"), Numbers.integer(moment.window, language: lang),
                      moment.window == capacity - unread ? SegmentPalette.color(.ack) : SegmentPalette.lost),
                .init(lang.t("left to send", "falta mandar"), Numbers.integer(max(exchange.setup.bytes - moment.next + 1, 0), language: lang), SegmentPalette.color(.data)),
            ])
        }
        .frame(maxWidth: 520 * s)
    }

    private func row(_ label: String, @ViewBuilder _ bar: () -> some View) -> some View {
        HStack(spacing: 10) {
            FigureTitle(label).fixedSize()
            bar()
        }
    }
}

private struct Silence: View {
    @Environment(\.appLanguage) private var lang
    let exchange: Exchange

    var body: some View {
        if exchange.stuck {
            FigureNote(lang.t("Longest silence on the wire: **no end**", "Maior silêncio no fio: **sem fim**"), color: SegmentPalette.lost, lines: .center)
        } else if let silence = exchange.silence {
            let length = Numbers.ms(silence.upperBound - silence.lowerBound, language: lang)
            FigureNote(lang.t("Longest silence on the wire: **\(length)**, from \(Numbers.integer(silence.lowerBound, language: lang)) to \(Numbers.ms(silence.upperBound, language: lang))",
                              "Maior silêncio no fio: **\(length)**, de \(Numbers.integer(silence.lowerBound, language: lang)) a \(Numbers.ms(silence.upperBound, language: lang))"), lines: .center)
        }
    }
}
