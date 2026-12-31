import SwiftUI

/// An event in an exchange of messages: a message from one lane to another, or a note on a lane.
package struct LaneEvent: Identifiable {
    package let id: Int
    let time: String?
    let from: Int
    let to: Int
    let title: String
    let detail: String?
    let tint: Color?
    let lost: Bool

    /// - lost: the message stops halfway, with a ×.
    package static func message(_ id: Int, time: String? = nil, from: Int, to: Int, _ title: String, detail: String? = nil, tint: Color? = nil, lost: Bool = false) -> Self {
        Self(id: id, time: time, from: from, to: to, title: title, detail: detail, tint: tint, lost: lost)
    }

    package static func note(_ id: Int, time: String? = nil, at lane: Int, _ title: String, detail: String? = nil, tint: Color? = nil) -> Self {
        Self(id: id, time: time, from: lane, to: lane, title: title, detail: detail, tint: tint, lost: false)
    }
}

/// An exchange of messages: one lane per participant, time running downward.
package struct LaneDiagram: View {
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let lanes: [String]
    let events: [LaneEvent]
    let selected: Int?
    let reached: Int?

    /// - selected: the highlighted event; later ones are dimmed. Nil highlights all.
    /// - reached: the index of the last one that has happened. Later ones keep their place without
    ///   showing, and the
    ///   arrow of the arriving one is drawn from one lane to the other.
    package init(lanes: [String], events: [LaneEvent], selected: Int? = nil, reached: Int? = nil) {
        self.lanes = lanes
        self.events = events
        self.selected = selected
        self.reached = reached
    }

    package var body: some View {
        let clock = events.contains { $0.time != nil }
        let clockWidth = 58 * scale.figureScale
        let lit = selected.flatMap { id in events.firstIndex { $0.id == id } } ?? events.count
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                if clock { Color.clear.frame(width: clockWidth, height: 1) }
                HStack(spacing: 0) {
                    ForEach(lanes.indices, id: \.self) { i in
                        // With large text, a one-word name shrinks: "execut/or" can't be read.
                        FigureTitle(lanes[i], mono: true)
                            .lineLimit(lanes[i].contains(" ") ? nil : 1)
                            .minimumScaleFactor(0.6)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                HStack(alignment: .top, spacing: 6) {
                    let happened = index <= reached ?? events.count
                    if clock {
                        Text(event.time ?? "")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: clockWidth, alignment: .trailing)
                            .padding(.top, 9)
                            .opacity(happened ? 1 : 0)
                    }
                    row(event, happened: happened)
                }
                .opacity(index <= lit ? 1 : 0.42)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(event))
                .accessibilityHidden(index > reached ?? events.count)
            }
        }
    }

    private func spoken(_ event: LaneEvent) -> String {
        let route = event.from == event.to ? lanes[event.from] : "\(lanes[event.from]) → \(lanes[event.to])"
        return [event.time, route, event.title, event.detail.map(MarkdownText.plain)].compactMap { $0 }.joined(separator: ", ")
    }

    private func row(_ event: LaneEvent, happened: Bool) -> some View {
        let tint = event.tint ?? accent
        return LaneRow(lanes: lanes.count, from: event.from, to: event.to, happened: happened) {
            VStack(spacing: 1) {
                FigureTitle(event.title, color: tint)
                if let detail = event.detail { FigureNote(detail, lines: .center) }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 5)
            .padding(.vertical, event.from == event.to ? 3 : 0)
            .opacity(happened ? 1 : 0)
            LaneArrow(leftwards: event.to < event.from, lost: event.lost)
                .trim(from: 0, to: happened ? 1 : 0)
                // A zero-length line with a round cap is a dot: one was left over per arrow when
                // going back to the start.
                .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: happened ? .round : .butt, lineJoin: .round))
                .opacity(event.from == event.to ? 0 : 1)
            ForEach(lanes.indices, id: \.self) { _ in Theme.hairline }
        }
    }
}

/// The text centered over the span between the two lanes, without leaving the figure, the arrow
/// below it and the lanes, which stop where they would pass behind the text. Before it happens
/// there is no text, and they run unbroken.
private struct LaneRow: Layout {
    let lanes: Int
    let from: Int
    let to: Int
    let happened: Bool
    private static let arrow: CGFloat = 12
    private static let above: CGFloat = 9
    private static let below: CGFloat = 3

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? CGFloat(lanes) * 200
        let text = subviews[0].sizeThatFits(.init(width: width, height: nil))
        return CGSize(width: width, height: Self.above + text.height + (from == to ? 0 : Self.arrow) + Self.below)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lane = bounds.width / CGFloat(lanes)
        let a = lane * (CGFloat(min(from, to)) + 0.5), b = lane * (CGFloat(max(from, to)) + 0.5)
        let text = subviews[0].sizeThatFits(.init(width: bounds.width, height: nil))
        let left = min(max((a + b) / 2 - text.width / 2, 0), bounds.width - text.width)
        let bottom = bounds.minY + Self.above + text.height
        subviews[0].place(at: CGPoint(x: bounds.minX + left, y: bounds.minY + Self.above), proposal: .init(text))
        subviews[1].place(at: CGPoint(x: bounds.minX + a + 4, y: bottom), proposal: .init(width: max(b - a - 8, 0), height: Self.arrow))
        for index in 0..<lanes {
            let x = lane * (CGFloat(index) + 0.5)
            let top = happened && (left...(left + text.width)).contains(x) ? bottom : bounds.minY
            subviews[2 + index].place(at: CGPoint(x: bounds.minX + x - 0.75, y: top), proposal: .init(width: 1.5, height: bounds.maxY - top))
        }
    }
}

private struct LaneArrow: Shape {
    let leftwards: Bool
    let lost: Bool

    func path(in rect: CGRect) -> Path {
        let start = CGPoint(x: leftwards ? rect.maxX : rect.minX, y: rect.midY)
        let far = leftwards ? rect.minX : rect.maxX
        let end = CGPoint(x: lost ? rect.midX : far, y: rect.midY)
        let back: CGFloat = leftwards ? 6 : -6
        return Path { path in
            path.move(to: start)
            path.addLine(to: end)
            if lost {
                path.move(to: CGPoint(x: end.x - 4, y: end.y - 4)); path.addLine(to: CGPoint(x: end.x + 4, y: end.y + 4))
                path.move(to: CGPoint(x: end.x + 4, y: end.y - 4)); path.addLine(to: CGPoint(x: end.x - 4, y: end.y + 4))
            } else {
                path.move(to: CGPoint(x: end.x + back, y: end.y - 4))
                path.addLine(to: end)
                path.addLine(to: CGPoint(x: end.x + back, y: end.y + 4))
            }
        }
    }
}
