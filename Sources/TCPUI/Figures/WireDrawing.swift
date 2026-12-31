import LearnCore
import LearnUI
import SwiftUI

/// A conversation between machines, in the order things happen.
struct WireScript {
    struct Trip {
        let from: Int
        let to: Int
        let label: String
        /// A second line under the label: an ack's window.
        var detail: String?
        let tint: Color
        var lost = false
    }

    enum Item: Equatable {
        /// A segment leaves or arrives: the position in `trips`.
        case departs(Int)
        case arrives(Int)
        /// Something that happens inside a machine.
        case happens(lane: Int, String)
    }

    struct Entry {
        let time: Int
        let item: Item
    }

    /// A wait on a machine, from entry `from` to entry `to`: a timer.
    struct Wait {
        let lane: Int
        let from: Int
        let to: Int
        let label: String
        var tint = SegmentPalette.retransmit
    }

    let lanes: [String]
    var trips: [Trip] = []
    var entries: [Entry] = []
    var waits: [Wait] = []
    /// False when the order matters and the instants don't come from anywhere.
    var clocked = true

    init(lanes: [String]) { self.lanes = lanes }

    /// Adds a segment that leaves at `sent` and arrives at `arrival`; the final order is by time.
    mutating func send(_ trip: Trip, sent: Int, arrival: Int) {
        trips.append(trip)
        insert(.init(time: sent, item: .departs(trips.count - 1)))
        if !trip.lost { insert(.init(time: arrival, item: .arrives(trips.count - 1))) }
    }

    mutating func insert(_ entry: Entry) {
        entries.insert(entry, at: entries.firstIndex { $0.time > entry.time } ?? entries.count)
    }

    func lane(_ item: Item) -> Int {
        switch item {
        case .departs(let trip): trips[trip].from
        case .arrives(let trip): trips[trip].to
        case .happens(let lane, _): lane
        }
    }

    func spoken(_ index: Int, _ lang: AppLanguage) -> String {
        let text = spoken(entries[index].item, lang)
        return clocked ? "\(Numbers.ms(entries[index].time, language: lang)), \(text)" : text
    }

    private func spoken(_ item: Item, _ lang: AppLanguage) -> String {
        switch item {
        case .departs(let id):
            let trip = trips[id], route = lang.t("\(lanes[trip.from]) to \(lanes[trip.to])", "\(lanes[trip.from]) para \(lanes[trip.to])")
            return "\(route): " + [trip.label, trip.detail].compactMap(\.self).joined(separator: ", ") + (trip.lost ? lang.t(", lost", ", perdido") : "")
        case .arrives(let id):
            return lang.t("\(trips[id].label) reaches \(lanes[trips[id].to])", "\(trips[id].label) chega a \(lanes[trips[id].to])")
        case .happens(let lane, let text):
            return "\(lanes[lane]): \(text)"
        }
    }
}

/// Where each entry falls vertically. Time is the height: a long gap is shrunk and gets the number.
struct WireRuler {
    struct Break: Equatable {
        let top: CGFloat
        let bottom: CGFloat
        let duration: Int
    }

    private(set) var y: [CGFloat] = []
    private(set) var breaks: [Break] = []
    private(set) var height: CGFloat = 0

    /// - unit: points per millisecond. - patience: from how many ms the gap is shrunk.
    /// - fall: the minimum a trip drops, so a short arrow doesn't lie over the next one.
    init(_ script: WireScript, unit: CGFloat, patience: Int, fall: CGFloat, scale: CGFloat) {
        var now = 16 * scale
        // How far down each lane is occupied by the previous label.
        var free = Array(repeating: CGFloat.zero, count: script.lanes.count)
        for (index, entry) in script.entries.enumerated() {
            let lane = script.lane(entry.item)
            if index > 0 {
                let before = script.entries[index - 1], elapsed = entry.time - before.time
                if elapsed > patience {
                    now = max(now, free[lane] - 10 * scale)
                    breaks.append(Break(top: now + 8 * scale, bottom: now + 44 * scale, duration: elapsed))
                    now += 56 * scale
                } else {
                    now += CGFloat(elapsed) * unit * scale
                }
                // The reply leaves from the point where the segment arrived.
                if case .arrives = before.item, case .departs = entry.item, elapsed == 0, script.lane(before.item) == lane {} else {
                    now = max(now, free[lane])
                }
            }
            if case .arrives(let id) = entry.item, let left = script.entries[..<index].firstIndex(where: { $0.item == .departs(id) }) {
                now = max(now, y[left] + fall * scale)
            }
            y.append(now)
            free[lane] = now + room(entry.item, script) * scale
        }
        height = now + 16 * scale
        if case .departs = script.entries.last?.item { height += 20 * scale }
    }

    private func room(_ item: WireScript.Item, _ script: WireScript) -> CGFloat {
        switch item {
        case .departs(let id): script.trips[id].detail == nil ? 16 : 29
        case .arrives: 13
        case .happens: 16
        }
    }
}

/// The conversation drawn: one lane per machine, time going down and each segment slanted by its
/// trip. `reach` is the height time has got to, and animates between one step and another: the
/// packets move.
struct WireDrawing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var textScale
    let script: WireScript
    /// The index of the last entry that has happened.
    let reached: Int
    var states: [String?] = []
    var unit: CGFloat = 1.5
    var patience = 120
    /// The maximum height; a taller conversation scrolls on its own to follow the present.
    var viewport: CGFloat = 330
    @State private var width = CGFloat.infinity

    var body: some View {
        let s = fitting
        let ruler = WireRuler(script, unit: unit, patience: patience, fall: script.lanes.count == 2 ? 14 : 27, scale: s)
        let shown = min(max(reached, 0), script.entries.count - 1)
        VStack(spacing: 0) {
            heads(s)
            WireCanvas(script: script, ruler: ruler, reach: ruler.y[shown], language: lang, scale: s, margins: margins(s))
                .frame(height: min(ruler.height, viewport * s))
                .clipped()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((max(0, shown - 2)...shown).map { script.spoken($0, lang) }.joined(separator: "; "))
    }

    /// The outer labels grow with the text and would eat the middle, until ana and web ended up on
    /// top of each other. When room runs short, this figure's font stops growing earlier, without
    /// getting smaller than normal.
    private var fitting: CGFloat {
        let s = textScale.figureScale, sides = margins(1)
        guard script.lanes.count == 2 else { return s }
        return min(s, max(width / (sides.0 + sides.1 + 100), 1))
    }

    /// The room for the outer labels: with two lanes they sit beside them, and the middle is for
    /// the arrows only.
    private func margins(_ s: CGFloat) -> (CGFloat, CGFloat) {
        let clock = WireCanvas.clockWidth(script, s), glyph = 6.7 * s
        guard script.lanes.count == 2 else { return (clock + 14 * s, clock + 14 * s) }
        let widths = [0, 1].map { lane in
            script.entries.filter { script.lane($0.item) == lane }.map { entry in
                switch entry.item {
                case .departs(let id): max(script.trips[id].label.count, script.trips[id].detail?.count ?? 0)
                case .arrives: 0
                case .happens(_, let text): text.count
                }
            }.max() ?? 0
        }
        return (clock + CGFloat(widths[0]) * glyph + 16 * s, clock + CGFloat(widths[1]) * glyph + 16 * s)
    }

    private func heads(_ s: CGFloat) -> some View {
        GeometryReader { proxy in
            ForEach(script.lanes.indices, id: \.self) { lane in
                VStack(spacing: 3) {
                    Text(script.lanes[lane])
                        .font(Theme.scaled(13, scale: s, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    if lane < states.count, let state = states[lane] {
                        Text(state)
                            .font(Theme.scaled(10.5, scale: s, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TokenPalette.type)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(TokenPalette.type.opacity(0.13), in: .capsule)
                            .contentTransition(.opacity)
                    }
                }
                .fixedSize()
                .position(x: WireCanvas.x(lane, of: script.lanes.count, width: proxy.size.width, margins: margins(s)), y: headHeight(s) / 2)
            }
        }
        .frame(height: headHeight(s))
    }

    private func headHeight(_ s: CGFloat) -> CGFloat { (states.isEmpty ? 24 : 46) * s }
}

private struct WireCanvas: View, @preconcurrency Animatable {
    let script: WireScript
    let ruler: WireRuler
    var reach: CGFloat
    let language: AppLanguage
    let scale: CGFloat
    let margins: (CGFloat, CGFloat)

    var animatableData: CGFloat {
        get { reach }
        set { reach = newValue }
    }

    private var s: CGFloat { scale.figureScale }
    private var beside: Bool { script.lanes.count == 2 }

    static func clockWidth(_ script: WireScript, _ s: CGFloat) -> CGFloat {
        guard script.clocked else { return 0 }
        let last = script.entries.map(\.time).max() ?? 0
        return (last >= 10_000 ? 44 : last >= 1000 ? 34 : 22) * s
    }

    static func x(_ lane: Int, of count: Int, width: CGFloat, margins: (CGFloat, CGFloat)) -> CGFloat {
        // In a wide card the lanes don't move apart endlessly: the trip would lie flat.
        let spare = max(width - margins.0 - margins.1 - (count == 2 ? 300 : 420), 0) / 2
        let left = margins.0 + spare, right = width - margins.1 - spare
        return left + (right - left) * CGFloat(lane) / CGFloat(max(count - 1, 1))
    }

    var body: some View {
        Canvas { ctx, size in
            let hidden = max(ruler.height - size.height, 0)
            ctx.translateBy(x: 0, y: -min(max(reach - size.height * 0.72, 0), hidden))
            let xs = script.lanes.indices.map { Self.x($0, of: script.lanes.count, width: size.width, margins: margins) }
            lanes(&ctx, xs)
            for wait in script.waits { draw(&ctx, wait, xs) }
            var last: [Int: Int] = [:]
            for (index, entry) in script.entries.enumerated() where ruler.y[index] <= reach + 0.5 {
                let lane = script.lane(entry.item)
                if last[lane] != entry.time { clock(&ctx, entry.time, lane: lane, y: ruler.y[index], xs) }
                last[lane] = entry.time
                switch entry.item {
                case .departs(let id): trip(&ctx, id, leaving: index, xs)
                case .arrives: break
                case .happens(_, let text): mark(&ctx, text, lane: lane, y: ruler.y[index], xs)
                }
            }
        }
    }

    private func font(_ size: CGFloat = 11, _ weight: Font.Weight = .semibold, mono: Bool = true) -> Font {
        Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: mono ? .monospaced : .default)
    }

    private func lanes(_ ctx: inout GraphicsContext, _ xs: [CGFloat]) {
        for x in xs {
            var top: CGFloat = 0
            for gap in ruler.breaks {
                line(&ctx, x, top, gap.top, [])
                line(&ctx, x, gap.top, gap.bottom, [2, 4])
                top = gap.bottom
            }
            line(&ctx, x, top, ruler.height, [])
        }
        // Where a wait has its name and length, the gap number would only confuse.
        for gap in ruler.breaks where gap.top < reach && !script.waits.contains(where: { ruler.y[$0.from] <= gap.top && ruler.y[$0.to] >= gap.bottom }) {
            let text = ctx.resolve(Text(Numbers.ms(gap.duration, language: language)).font(font(12, mono: false)).foregroundStyle(Theme.secondary))
            // Between the first two lanes: in the middle of the drawing, with three, runs the middle lane.
            ctx.draw(text, at: CGPoint(x: (xs[0] + xs[1]) / 2, y: (gap.top + gap.bottom) / 2))
        }
    }

    private func line(_ ctx: inout GraphicsContext, _ x: CGFloat, _ top: CGFloat, _ bottom: CGFloat, _ dash: [CGFloat]) {
        guard bottom > top else { return }
        var path = Path()
        path.move(to: CGPoint(x: x, y: top))
        path.addLine(to: CGPoint(x: x, y: bottom))
        ctx.stroke(path, with: .color(Theme.tertiary.opacity(0.55)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: dash))
    }

    /// A wait, attached to the lane on the arrow side.
    private func draw(_ ctx: inout GraphicsContext, _ wait: WireScript.Wait, _ xs: [CGFloat]) {
        let top = ruler.y[wait.from], bottom = min(reach, ruler.y[wait.to])
        guard bottom > top else { return }
        let inward: CGFloat = wait.lane == 0 ? 1 : -1, x = xs[wait.lane] + 5 * inward
        ctx.fill(Path(roundedRect: CGRect(x: x - 2, y: top, width: 4, height: bottom - top), cornerRadius: 2), with: .color(wait.tint.opacity(0.8)))
        // The name fits where time was shrunk, or in the middle of a wait during which nothing
        // travels: elsewhere the arrows pass.
        let end = ruler.y[wait.to], quiet = wait.to == wait.from + 1 && bottom == end
        guard let gap = ruler.breaks.first(where: { $0.top >= top && $0.bottom <= bottom }).map({ ($0.top + $0.bottom) / 2 }) ?? (quiet ? (top + end) / 2 : nil) else { return }
        let text = ctx.resolve(Text(wait.label).font(font(11, mono: false)).foregroundStyle(wait.tint))
        ctx.draw(text, at: CGPoint(x: x + 6 * inward, y: gap), anchor: wait.lane == 0 ? .leading : .trailing)
    }

    private func clock(_ ctx: inout GraphicsContext, _ time: Int, lane: Int, y: CGFloat, _ xs: [CGFloat]) {
        guard script.clocked, lane == 0 || lane == xs.count - 1 else { return }
        let first = lane == 0
        let text = ctx.resolve(Text(verbatim: Numbers.integer(time, language: language)).font(font(10.5, .regular)).foregroundStyle(Theme.secondary))
        let away = beside ? (first ? margins.0 : margins.1) - Self.clockWidth(script, s) : 8 * s
        ctx.draw(text, at: CGPoint(x: xs[lane] + (first ? -away : away), y: y), anchor: first ? .trailing : .leading)
    }

    private func mark(_ ctx: inout GraphicsContext, _ words: String, lane: Int, y: CGFloat, _ xs: [CGFloat]) {
        ctx.fill(Path(ellipseIn: CGRect(x: xs[lane] - 3.5, y: y - 3.5, width: 7, height: 7)), with: .color(Theme.text))
        side(&ctx, words, nil, Theme.text, lane: lane, y: y, xs)
    }

    /// The label on the outer side of the lane; on the middle one, to its right.
    private func side(_ ctx: inout GraphicsContext, _ words: String, _ detail: String?, _ tint: Color, lane: Int, y: CGFloat, _ xs: [CGFloat]) {
        let first = lane == 0 && beside, x = xs[lane] + (first ? -8 : 8), anchor: UnitPoint = first ? .trailing : .leading
        ctx.draw(ctx.resolve(Text(words).font(font()).foregroundStyle(tint)), at: CGPoint(x: x, y: y), anchor: anchor)
        guard let detail else { return }
        ctx.draw(ctx.resolve(Text(detail).font(font(11, .regular)).foregroundStyle(tint)), at: CGPoint(x: x, y: y + 13 * s), anchor: anchor)
    }

    private func trip(_ ctx: inout GraphicsContext, _ id: Int, leaving index: Int, _ xs: [CGFloat]) {
        let trip = script.trips[id], right = trip.to > trip.from
        let start = CGPoint(x: xs[trip.from] + (right ? 2 : -2), y: ruler.y[index])
        let arrival = script.entries.firstIndex { $0.item == .arrives(id) }
        let end = CGPoint(x: xs[trip.to] + (right ? -2 : 2), y: arrival.map { ruler.y[$0] } ?? start.y + 34 * s)
        let whole = trip.lost ? 0.5 : 1
        let progress = min(max((reach - start.y) / max(end.y - start.y, 1), 0.12), whole)
        let tip = CGPoint(x: start.x + (end.x - start.x) * progress, y: start.y + (end.y - start.y) * progress)
        let color = trip.lost && progress >= whole ? SegmentPalette.lost : trip.tint, stroke = StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)

        var path = Path()
        path.move(to: start)
        path.addLine(to: tip)
        ctx.stroke(path, with: .color(color), style: stroke)
        let angle = atan2(end.y - start.y, end.x - start.x)
        if trip.lost, progress >= whole {
            cross(&ctx, tip)
        } else if progress >= 1 {
            var head = Path()
            for turn in [CGFloat.pi * 0.84, -CGFloat.pi * 0.84] {
                head.move(to: tip)
                head.addLine(to: CGPoint(x: tip.x + 8 * cos(angle + turn), y: tip.y + 8 * sin(angle + turn)))
            }
            ctx.stroke(head, with: .color(color), style: stroke)
        } else {
            ctx.fill(Path(roundedRect: CGRect(x: tip.x - 5.5, y: tip.y - 4, width: 11, height: 8), cornerRadius: 2.5), with: .color(color))
        }

        if beside {
            side(&ctx, trip.label, trip.detail, color, lane: trip.from, y: start.y, xs)
        } else {
            // With three lanes there is no outer side for the middle one: the label lies along the
            // arrow, in its middle.
            let text = ctx.resolve(Text(trip.label).font(font()).foregroundStyle(color))
            var turned = ctx
            turned.translateBy(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            turned.rotate(by: .radians(right ? angle : angle - .pi))
            // The × of a lost trip is in the middle of the arrow, right under the label.
            turned.draw(text, at: CGPoint(x: 0, y: trip.lost ? -8 : -2), anchor: .bottom)
        }
    }

    private func cross(_ ctx: inout GraphicsContext, _ p: CGPoint) {
        var path = Path()
        for (dx, dy) in [(1.0, 1.0), (1.0, -1.0)] {
            path.move(to: CGPoint(x: p.x - 5 * dx, y: p.y - 5 * dy))
            path.addLine(to: CGPoint(x: p.x + 5 * dx, y: p.y + 5 * dy))
        }
        ctx.stroke(path, with: .color(SegmentPalette.lost), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
    }
}
