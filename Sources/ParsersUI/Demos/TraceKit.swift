import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

// Pieces shared by the figures that walk over a ParsersCore trace: the transport with the step's
// drawing, counters, a color legend and each piece's position for the lines between them.

/// The transport and the drawing of the current step. In a test screenshot the step comes from
/// `\.figureStep`.
struct TraceSteps<Drawing: View>: View {
    @Environment(\.figureStep) private var photographed
    @Environment(\.accessibilityReduceMotion) private var still
    @Binding var step: Int
    let messages: [String]
    var kind: (Int) -> StepKind = { _ in .other }
    @ViewBuilder let drawing: (Int) -> Drawing

    private var current: Int { min(max(photographed ?? step, 0), messages.count - 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: messages.count, message: messages[current],
                kind: kind(current), reserving: Self.longest(messages)
            )
            drawing(current)
                .animation(still ? nil : .smooth(duration: 0.4), value: current)
        }
    }

    /// Measuring all the messages of a thousand-step trace would cost more than the drawing: the
    /// longest ones are enough.
    private static func longest(_ messages: [String]) -> [String] {
        Array(Set(messages).sorted { RichText.plain($0).count > RichText.plain($1).count }.prefix(3))
    }
}

/// A large number with what it counts.
struct TraceCounter: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let value: Int
    let color: Color

    /// - one: the title when the number is 1.
    init(_ title: String, one: String? = nil, _ value: Int, color: Color = Theme.text) {
        self.title = value == 1 ? one ?? title : title
        self.value = value
        self.color = color
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value.formatted(.number.locale(app.language.locale)))
                .font(.system(size: 19 * scale, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size: 11 * scale))
                .foregroundStyle(Theme.secondary)
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// What each color means, with its sample.
struct TraceLegend: View {
    @Environment(\.textScale) private var scale
    let entries: [(name: String, color: Color, dashed: Bool)]

    var body: some View {
        FlowLayout(spacing: 14, centered: true) {
            ForEach(entries, id: \.name) { entry in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(entry.color.opacity(entry.dashed ? 0.06 : 0.28))
                        .strokeBorder(entry.color, style: StrokeStyle(lineWidth: 1.2, dash: entry.dashed ? [3, 2] : []))
                        .frame(width: 16 * scale, height: 11 * scale)
                    Text(entry.name).font(.system(size: 11 * scale)).foregroundStyle(Theme.secondary)
                }
                .fixedSize()
            }
        }
    }
}

/// A segmented choice, or a menu when the names don't fit side by side.
struct TracePicker<Value: Hashable>: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            picker.pickerStyle(.segmented).fixedSize()
            picker.pickerStyle(.menu).fixedSize()
        }
        .labelsHidden()
        .segmentedSize(scale)
    }

    private var picker: some View {
        Picker(label, selection: $selection) {
            ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
        }
    }
}

// MARK: - Lines between pieces

/// Where each piece ended up, so a line can leave one and reach another in any layout.
struct PieceFrames: PreferenceKey {
    static var defaultValue: [AnyHashable: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [AnyHashable: Anchor<CGRect>], nextValue: () -> [AnyHashable: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    func pieceFrame(_ id: some Hashable) -> some View {
        anchorPreference(key: PieceFrames.self, value: .bounds) { [AnyHashable(id): $0] }
    }
}

/// A line with a tip between two points, curved, that draws itself from source to destination.
struct TraceArrow: Shape {
    var from: CGPoint
    var to: CGPoint
    /// How far the curve departs from the straight line, in points.
    var bend: CGFloat = 0
    var head: CGFloat = 7

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let dx = to.x - from.x, dy = to.y - from.y
        let length = max(hypot(dx, dy), 1)
        let control = CGPoint(x: (from.x + to.x) / 2 - dy / length * bend, y: (from.y + to.y) / 2 + dx / length * bend)
        let angle = atan2(to.y - control.y, to.x - control.x)
        return Path { p in
            p.move(to: from)
            p.addQuadCurve(to: to, control: control)
            guard head > 0 else { return }
            for side in [CGFloat.pi * 0.84, -.pi * 0.84] {
                p.move(to: to)
                p.addLine(to: CGPoint(x: to.x + head * cos(angle + side), y: to.y + head * sin(angle + side)))
            }
        }
    }
}

/// Gives the drawing the width it has, up to a limit, and centers it in the rest. Below `least`,
/// the drawing stops shrinking and scrolls sideways.
struct FillWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    var least: CGFloat = 0
    let limit: CGFloat
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0, width < least {
                ScrollView(.horizontal) { content(least).padding(.bottom, 2) }.scrollIndicators(.visible).horizontalScrollFade()
            } else if width > 0 {
                content(min(width, limit)).frame(maxWidth: .infinity)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity)
    }
}
