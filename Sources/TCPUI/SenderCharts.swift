import Accessibility
import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// How each segment appears in the sender charts: label, color, and VoiceOver description.
enum MessageStyle {
    static let retransmitMark = "↻"

    static func name(_ m: SenderTrace.Message) -> String {
        let tcp = m.tcp
        switch tcp.kind {
        case .syn: return "SYN"
        case .synack: return "SYN+ACK"
        case .rst: return "RST"
        case .fin: return m.outbound ? "FIN \(m.seq)" : "FIN+ACK \(tcp.relAck ?? 0)"
        case .data: return "DATA \(m.seq)" + (tcp.flags.contains("FIN") ? " FIN" : "")
        case .ack: return "ACK \(tcp.relAck ?? 0)"
        }
    }

    static func label(_ m: SenderTrace.Message) -> String {
        m.retransmit ? name(m) + " " + retransmitMark : name(m)
    }

    static func color(_ m: SenderTrace.Message) -> Color {
        if m.retransmit { return SegmentPalette.retransmit }
        switch m.tcp.kind {
        case .syn, .synack: return SegmentPalette.color(.syn)
        case .data: return SegmentPalette.color(.data)
        case .ack: return SegmentPalette.color(.ack)
        case .fin: return SegmentPalette.color(.fin)
        case .rst: return SegmentPalette.color(.rst)
        }
    }

    static func spoken(_ m: SenderTrace.Message, in trace: SenderTrace, step: Int, language: AppLanguage = .en) -> String {
        let from = m.outbound ? trace.sender : trace.receiver
        let to = m.outbound ? trace.receiver : trace.sender
        let fate = switch (m.fate, m.endStep <= step) {
        case (.lost, true): language.t("lost", "perdido")
        case (.arrived, true): language.t("arrived", "chegou")
        default: language.t("in transit", "a caminho")
        }
        let retx = m.retransmit ? language.t(", retransmitted", ", retransmitido") : ""
        let at = Numbers.ms(m.sentAt, language: language)
        return language.t(
            "\(name(m))\(retx), from \(from) to \(to) at \(at): \(fate)",
            "\(name(m))\(retx), de \(from) para \(to) aos \(at): \(fate)"
        )
    }
}

enum StageChart {
    static let grid = Color.white.opacity(0.10)
    static let axisLabel = Stage.address
    static let lostLine = Color(hex: 0x9E9EA6)
    static let lostLabel = Color(hex: 0xC4C4CC)
    static let lostMark = Color(hex: 0x3A1D1D)
    static let now = Color.white.opacity(0.45)
}

struct TimeScale {
    struct Gap: Hashable {
        let y: CGFloat
        let ms: Int
    }

    private var knots: [(step: Int, y: CGFloat)] = []
    private(set) var gaps: [Gap] = []
    private(set) var height: CGFloat = 0

    static let pointsPerMs: CGFloat = 1.1
    static let minimumSpacing: CGFloat = 17
    static let longestRun = 90
    static let gapHeight: CGFloat = 34

    /// - unit: how much the spacing grows with the labels.
    init(events: [(step: Int, t: Int)], top: CGFloat, unit: CGFloat) {
        var seen = Set<Int>()
        let sorted = events.sorted { $0.step < $1.step }.filter { seen.insert($0.step).inserted }
        guard let first = sorted.first else { height = top; return }
        var y = top
        knots.append((first.step, y))
        for (a, b) in zip(sorted, sorted.dropFirst()) {
            let dt = b.t - a.t
            if dt > Self.longestRun {
                gaps.append(Gap(y: y + Self.gapHeight * unit / 2, ms: dt))
                y += Self.gapHeight * unit
            } else {
                y += max(CGFloat(dt) * Self.pointsPerMs, Self.minimumSpacing) * unit
            }
            knots.append((b.step, y))
        }
        height = y
    }

    func y(_ step: Int) -> CGFloat {
        guard let first = knots.first, let last = knots.last else { return 0 }
        if step <= first.step { return first.y }
        for (a, b) in zip(knots, knots.dropFirst()) where step <= b.step {
            return a.y + (b.y - a.y) * CGFloat(step - a.step) / CGFloat(b.step - a.step)
        }
        return last.y
    }
}

/// Top-to-bottom conversation between the two endpoints.
struct SequenceDiagram: View {
    let trace: SenderTrace
    let step: Int
    let zoom: CGFloat
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    /// Labels, spacing, and marks grow together with the window and the text scale.
    private var unit: CGFloat { zoom * min(max(scale, 1), 1.3) }
    private var labelSize: CGFloat { 11 * unit }
    private var mono: Font { .system(size: labelSize, weight: .semibold, design: .monospaced) }
    private var hostsHeight: CGFloat { max(22, labelSize * 2.1) }

    /// Each lane leaves its side the room of the longest label there.
    private func lanes(for width: CGFloat) -> (left: CGFloat, right: CGFloat) {
        func margin(outbound: Bool) -> CGFloat {
            let longest = trace.messages.filter { $0.outbound == outbound }.map { MessageStyle.label($0).count }.max() ?? 0
            return max(CGFloat(longest) * labelSize * 0.63 + 10, 36)
        }
        let left = margin(outbound: true)
        return (left, max(left + 60, width - margin(outbound: false)))
    }

    /// Spread out to fill the height when the whole conversation is shorter than it.
    private func timeScale(filling viewport: CGFloat) -> TimeScale {
        let events = trace.messages.flatMap { [($0.sentStep, $0.sentAt), ($0.endStep, $0.endAt)] }
        let natural = TimeScale(events: events, top: labelSize * 1.3, unit: unit)
        let spare = viewport / (natural.height + Self.tail)
        guard spare > 1 else { return natural }
        return TimeScale(events: events, top: labelSize * 1.3, unit: unit * min(spare, 1.8))
    }

    private static let tail: CGFloat = 24

    var body: some View {
        VStack(spacing: 0) {
            hosts
            diagram(height: height - hostsHeight)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(lang.t(
            "Sequence diagram between \(trace.sender) and \(trace.receiver)",
            "Diagrama de sequência entre \(trace.sender) e \(trace.receiver)"
        ))
    }

    private var hosts: some View {
        GeometryReader { geo in
            let lane = lanes(for: geo.size.width)
            Text(trace.sender).position(x: lane.left, y: geo.size.height / 2)
            Text(trace.receiver).position(x: lane.right, y: geo.size.height / 2)
        }
        .font(mono)
        .foregroundStyle(Stage.text)
        .frame(height: hostsHeight)
        .accessibilityHidden(true)
    }

    private func diagram(height: CGFloat) -> some View {
        let timeScale = timeScale(filling: height)
        let sent = trace.messages.filter { $0.sentStep <= step }
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                Canvas { ctx, size in draw(&ctx, size: size, scale: timeScale) }
                    .frame(height: max(timeScale.height + Self.tail, height))
                    .overlay(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            Color.clear.frame(width: 1, height: max(0, timeScale.y(step) - height * 0.45))
                            Color.clear.frame(width: 1, height: 1).id("now")
                        }
                    }
                    .accessibilityLabel(sent.isEmpty
                        ? lang.t("No segments yet", "Nenhum segmento ainda")
                        : lang.t("\(sent.count) segments so far", "\(sent.count) segmentos até agora"))
                    .accessibilityChildren {
                        ForEach(sent) { m in Text(MessageStyle.spoken(m, in: trace, step: step, language: lang)) }
                    }
            }
            .onChange(of: step, initial: true) { _, _ in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { proxy.scrollTo("now", anchor: .top) }
            }
            .frame(height: height)
            // Labels scrolling out fade under the host names instead of being cut in half.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 10)
                    Color.black
                }
            }
        }
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, scale: TimeScale) {
        let lane = lanes(for: size.width)
        let left = lane.left
        let right = lane.right

        for x in [left, right] {
            var life = Path()
            var y: CGFloat = 0
            for gap in scale.gaps {
                life.move(to: CGPoint(x: x, y: y))
                life.addLine(to: CGPoint(x: x, y: gap.y - 6))
                y = gap.y + 6
                var mark = Path()
                mark.move(to: CGPoint(x: x - 6, y: gap.y - 2))
                mark.addLine(to: CGPoint(x: x + 6, y: gap.y - 6))
                mark.move(to: CGPoint(x: x - 6, y: gap.y + 6))
                mark.addLine(to: CGPoint(x: x + 6, y: gap.y + 2))
                ctx.stroke(mark, with: .color(Stage.address.opacity(0.75)), lineWidth: 1.5)
            }
            life.move(to: CGPoint(x: x, y: y))
            life.addLine(to: CGPoint(x: x, y: size.height))
            ctx.stroke(life, with: .color(Stage.nodeBorder), lineWidth: 1.75)
        }
        for gap in scale.gaps {
            let text = (gap.ms >= 1000 ? "≈ " : "") + Numbers.duration(gap.ms, language: lang) + lang.t(" quiet", " sem novidade")
            ctx.draw(Text(text).font(.system(size: labelSize, weight: .medium)).foregroundStyle(Stage.address),
                     at: CGPoint(x: (left + right) / 2, y: gap.y))
        }

        let nowY = scale.y(step)
        var now = Path()
        now.move(to: CGPoint(x: left - 30, y: nowY))
        now.addLine(to: CGPoint(x: right + 30, y: nowY))
        ctx.stroke(now, with: .color(StageChart.now), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

        for m in trace.messages where m.sentStep <= step {
            let color = MessageStyle.color(m)
            let fromX = m.outbound ? left : right
            let toX = m.outbound ? right : left
            let start = CGPoint(x: fromX, y: scale.y(m.sentStep))
            let finish = scale.y(m.endStep)
            let reach: CGFloat = m.fate == .lost ? 0.5 : 1
            let done = m.endStep <= step
            let progress = done || finish <= start.y ? 1 : min(1, max(0, (nowY - start.y) / (finish - start.y)))
            let end = CGPoint(
                x: fromX + (toX - fromX) * reach * progress,
                y: start.y + (finish - start.y) * progress
            )

            var line = Path()
            line.move(to: start)
            line.addLine(to: end)
            let lost = m.fate == .lost && done
            ctx.stroke(line, with: .color(lost ? StageChart.lostLine : color),
                       style: StrokeStyle(lineWidth: 2 * zoom, dash: lost ? [4, 4] : []))

            if lost {
                cross(&ctx, at: end)
            } else if done || progress > 0.05 {
                arrowHead(&ctx, from: start, to: end, color: color)
            }

            let label = Text(MessageStyle.label(m)).font(mono).foregroundStyle(lost ? StageChart.lostLabel : color)
            if m.outbound {
                ctx.draw(label, at: CGPoint(x: left - 8, y: start.y + 3), anchor: .trailing)
            } else {
                ctx.draw(label, at: CGPoint(x: right + 8, y: start.y + 3), anchor: .leading)
            }
        }
    }

    private func arrowHead(_ ctx: inout GraphicsContext, from: CGPoint, to: CGPoint, color: Color) {
        let angle = atan2(to.y - from.y, to.x - from.x)
        let size = 8 * unit
        var head = Path()
        head.move(to: to)
        head.addLine(to: CGPoint(x: to.x - size * cos(angle - .pi / 7), y: to.y - size * sin(angle - .pi / 7)))
        head.addLine(to: CGPoint(x: to.x - size * cos(angle + .pi / 7), y: to.y - size * sin(angle + .pi / 7)))
        head.closeSubpath()
        ctx.fill(head, with: .color(color))
    }

    private func cross(_ ctx: inout GraphicsContext, at p: CGPoint) {
        let radius = 7 * unit, arm = 3 * unit
        let circle = Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius))
        ctx.fill(circle, with: .color(StageChart.lostMark))
        ctx.stroke(circle, with: .color(Theme.fail), lineWidth: 1.5 * unit)
        var x = Path()
        x.move(to: CGPoint(x: p.x - arm, y: p.y - arm))
        x.addLine(to: CGPoint(x: p.x + arm, y: p.y + arm))
        x.move(to: CGPoint(x: p.x + arm, y: p.y - arm))
        x.addLine(to: CGPoint(x: p.x - arm, y: p.y + arm))
        ctx.stroke(x, with: .color(Theme.fail), lineWidth: 1.5 * unit)
    }
}

/// tcptrace-style time-sequence plot.
struct TimeSequenceChart: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let trace: SenderTrace
    let step: Int
    let clock: Int
    let zoom: CGFloat

    private var labelSize: CGFloat { 11 * zoom * min(max(scale, 1), 1.3) }
    private var insets: EdgeInsets {
        EdgeInsets(
            top: 14,
            leading: max(50, labelSize * 4.8),
            bottom: max(24, labelSize * 2.3),
            trailing: 12
        )
    }

    var body: some View {
        let data = TimeSequenceData(trace: trace, step: step, language: lang)
        Canvas { ctx, size in draw(&ctx, size: size, data: data) }
            .accessibilityElement()
            .accessibilityLabel(lang.t("Time × sequence for \(trace.sender)", "Tempo × sequência de \(trace.sender)"))
            .accessibilityValue(data.summary)
            .accessibilityChartDescriptor(data)
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, data: TimeSequenceData) {
        let plot = CGRect(
            x: insets.leading, y: insets.top,
            width: max(40, size.width - insets.leading - insets.trailing),
            height: max(40, size.height - insets.top - insets.bottom)
        )
        let maxT = max(trace.lastAt, 1)
        let maxSeq = max(trace.span, 1)
        func x(_ t: Int) -> CGFloat { plot.minX + plot.width * CGFloat(t) / CGFloat(maxT) }
        func y(_ s: Int) -> CGFloat { plot.maxY - plot.height * CGFloat(s) / CGFloat(maxSeq) }
        let axisFont = Font.system(size: labelSize, weight: .medium, design: .monospaced)

        for s in Self.ticks(upTo: maxSeq) {
            var grid = Path()
            grid.move(to: CGPoint(x: plot.minX, y: y(s)))
            grid.addLine(to: CGPoint(x: plot.maxX, y: y(s)))
            ctx.stroke(grid, with: .color(StageChart.grid), lineWidth: 1)
            ctx.draw(Text(Numbers.integer(s, language: lang)).font(axisFont).foregroundStyle(StageChart.axisLabel),
                     at: CGPoint(x: plot.minX - 6, y: y(s)), anchor: .trailing)
        }
        for t in Self.ticks(upTo: maxT) {
            ctx.draw(Text(Numbers.duration(t, language: lang)).font(axisFont).foregroundStyle(StageChart.axisLabel),
                     at: CGPoint(x: x(t), y: plot.maxY + labelSize * 1.15))
        }
        var axes = Path()
        axes.move(to: CGPoint(x: plot.minX, y: plot.minY))
        axes.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
        axes.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
        ctx.stroke(axes, with: .color(Stage.nodeBorder), lineWidth: 1.75)

        var clipped = ctx
        clipped.clip(to: Path(plot.insetBy(dx: -4, dy: -4)))

        var ackLine = Path()
        var windowLine = Path()
        var acked = 0
        var limitY: CGFloat?
        ackLine.move(to: CGPoint(x: x(0), y: y(0)))
        for a in data.acks {
            let ack = max(acked, a.tcp.relAck ?? acked)
            ackLine.addLine(to: CGPoint(x: x(a.endAt), y: y(acked)))
            ackLine.addLine(to: CGPoint(x: x(a.endAt), y: y(ack)))
            let limit = y(ack + max(a.tcp.window, 1))
            if let limitY {
                windowLine.addLine(to: CGPoint(x: x(a.endAt), y: limitY))
                windowLine.addLine(to: CGPoint(x: x(a.endAt), y: limit))
            } else {
                windowLine.move(to: CGPoint(x: x(a.endAt), y: limit))
            }
            limitY = limit
            acked = ack
        }
        ackLine.addLine(to: CGPoint(x: x(clock), y: y(acked)))
        if let limitY { windowLine.addLine(to: CGPoint(x: x(clock), y: limitY)) }
        clipped.stroke(windowLine, with: .color(SegmentPalette.color(.ack).opacity(0.75)), style: StrokeStyle(lineWidth: 1.25 * zoom, dash: [4, 3]))
        clipped.stroke(ackLine, with: .color(SegmentPalette.color(.ack)), lineWidth: 2 * zoom)

        for m in data.sent {
            let color = MessageStyle.color(m)
            let px = x(m.sentAt)
            let bottom = y(m.seq)
            let top = y(m.seq + m.length)
            var bar = Path()
            bar.move(to: CGPoint(x: px, y: bottom))
            bar.addLine(to: CGPoint(x: px, y: top))
            let cap = 3 * zoom
            bar.move(to: CGPoint(x: px - cap, y: bottom))
            bar.addLine(to: CGPoint(x: px + cap, y: bottom))
            bar.move(to: CGPoint(x: px - cap, y: top))
            bar.addLine(to: CGPoint(x: px + cap, y: top))
            clipped.stroke(bar, with: .color(color), lineWidth: 2 * zoom)
            if m.retransmit {
                ctx.draw(Text(MessageStyle.retransmitMark).font(.system(size: labelSize, weight: .bold)).foregroundStyle(color),
                         at: CGPoint(x: px, y: top - labelSize * 0.75))
            }
            if m.fate == .lost, m.endStep <= step {
                let mid = CGPoint(x: px, y: (bottom + top) / 2)
                let circle = Path(ellipseIn: CGRect(x: mid.x - 6 * zoom, y: mid.y - 6 * zoom, width: 12 * zoom, height: 12 * zoom))
                clipped.fill(circle, with: .color(StageChart.lostMark))
                clipped.stroke(circle, with: .color(Theme.fail), lineWidth: 1.5)
            }
        }

        var now = Path()
        now.move(to: CGPoint(x: x(clock), y: plot.minY))
        now.addLine(to: CGPoint(x: x(clock), y: plot.maxY))
        clipped.stroke(now, with: .color(StageChart.now), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
    }

    static func ticks(upTo max: Int) -> [Int] {
        let raw = Double(max) / 4
        let magnitude = pow(10, floor(log10(raw)))
        let step = [1.0, 2, 2.5, 5, 10].map { $0 * magnitude }.first { $0 >= raw } ?? raw
        return stride(from: 0, through: Double(max), by: step).map { Int($0) }
    }
}

private struct TimeSequenceData: AXChartDescriptorRepresentable {
    let trace: SenderTrace
    let step: Int
    let language: AppLanguage
    let sent: [SenderTrace.Message]
    let acks: [SenderTrace.Message]

    init(trace: SenderTrace, step: Int, language: AppLanguage) {
        self.trace = trace
        self.step = step
        self.language = language
        sent = trace.messages.filter { $0.outbound && $0.sentStep <= step && $0.length > 0 }
        acks = trace.messages.filter { !$0.outbound && $0.fate == .arrived && $0.endStep <= step }
    }

    private var lastAck: Int {
        acks.reduce(0) { max($0, $1.tcp.relAck ?? $0) }
    }

    var summary: String {
        guard !sent.isEmpty else { return language.t("Nothing sent yet.", "Nada enviado ainda.") }
        let retransmitted = sent.filter(\.retransmit).count
        let lost = sent.filter { $0.fate == .lost && $0.endStep <= step }.count
        var parts = [sent.count == 1
            ? language.t("1 segment sent", "1 segmento enviado")
            : language.t("\(sent.count) segments sent", "\(sent.count) segmentos enviados")]
        if retransmitted > 0 {
            parts.append(retransmitted == 1
                ? language.t("1 retransmitted", "1 retransmitido")
                : language.t("\(retransmitted) retransmitted", "\(retransmitted) retransmitidos"))
        }
        if lost > 0 {
            parts.append(lost == 1
                ? language.t("1 lost", "1 perdido")
                : language.t("\(lost) lost", "\(lost) perdidos"))
        }
        let ackStr = Numbers.integer(lastAck, language: language)
        let spanStr = Numbers.integer(trace.span, language: language)
        parts.append(language.t("ack at \(ackStr) of \(spanStr)", "ack em \(ackStr) de \(spanStr)"))
        return parts.joined(separator: ", ") + "."
    }

    func makeChartDescriptor() -> AXChartDescriptor {
        let lang = language
        let time = AXNumericDataAxisDescriptor(
            title: lang.t("Time", "Tempo"), range: 0...Double(max(trace.lastAt, 1)), gridlinePositions: []
        ) { Numbers.ms(Int($0), language: lang) }
        let sequence = AXNumericDataAxisDescriptor(
            title: lang.t("Sequence number", "Número de sequência"), range: 0...Double(max(trace.span, 1)), gridlinePositions: []
        ) { Numbers.integer(Int($0), language: lang) }

        func points(_ messages: [SenderTrace.Message]) -> [AXDataPoint] {
            messages.map {
                AXDataPoint(x: Double($0.sentAt), y: Double($0.seq + $0.length),
                            label: MessageStyle.spoken($0, in: trace, step: step, language: lang))
            }
        }
        let ackPoints = acks.map {
            AXDataPoint(x: Double($0.endAt), y: Double($0.tcp.relAck ?? 0), label: MessageStyle.name($0))
        }
        return AXChartDescriptor(
            title: lang.t("Time × sequence from \(trace.sender) to \(trace.receiver)", "Tempo × sequência de \(trace.sender) para \(trace.receiver)"),
            summary: summary,
            xAxis: time,
            yAxis: sequence,
            additionalAxes: [],
            series: [
                AXDataSeriesDescriptor(name: lang.t("Segments sent", "Segmentos enviados"), isContinuous: false, dataPoints: points(sent.filter { !$0.retransmit })),
                AXDataSeriesDescriptor(name: lang.t("Retransmitted", "Retransmitidos"), isContinuous: false, dataPoints: points(sent.filter(\.retransmit))),
                AXDataSeriesDescriptor(name: lang.t("Ack received", "Ack recebido"), isContinuous: true, dataPoints: ackPoints),
            ]
        )
    }
}
