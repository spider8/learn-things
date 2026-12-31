import LearnCore
import LearnUI
import SwiftUI

// What the course figures share: the drawing area, the stroke and the controls.

/// A drawing of fixed natural size that fits whatever width there is. `onDrag` receives the
/// pointer's position in drawing units; `onRelease` says it let go.
struct FigureScene: View {
    @Environment(\.textScale) private var scale
    let natural: CGSize
    let label: String
    var onDrag: ((CGPoint) -> Void)?
    var onRelease: () -> Void
    let draw: (FigurePen) -> Void

    init(_ width: CGFloat, _ height: CGFloat, label: String, onDrag: ((CGPoint) -> Void)? = nil, onRelease: @escaping () -> Void = {}, draw: @escaping (FigurePen) -> Void) {
        natural = CGSize(width: width, height: height)
        self.label = label
        self.onDrag = onDrag
        self.onRelease = onRelease
        self.draw = draw
    }

    var body: some View {
        let full = natural.width * scale.figureScale
        // The drawing's text is 12 pt: at this scale it still reaches 10.
        FitDiagram(natural: natural, readable: 10 / 12, upTo: scale.figureScale) { zoom in
            Canvas { context, _ in draw(FigurePen(context: context, zoom: zoom)) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged {
                    onDrag?(CGPoint(x: $0.location.x / zoom, y: $0.location.y / zoom))
                }.onEnded { _ in onRelease() }, isEnabled: onDrag != nil)
        }
        .frame(idealWidth: full, maxWidth: full)
        .figureDescription(label)
    }
}

/// A figure's stroke, in drawing units: the scale comes in here and nowhere else.
struct FigurePen {
    let context: GraphicsContext
    let zoom: CGFloat

    private func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * zoom, y: p.y * zoom) }

    func line(_ points: [CGPoint], _ color: Color, width: CGFloat = 1.5, dash: [CGFloat] = [], closed: Bool = false) {
        let path = Path { $0.addLines(points.map(at)); if closed { $0.closeSubpath() } }
        context.stroke(path, with: .color(color), style: StrokeStyle(
            lineWidth: width * zoom, lineCap: .round, lineJoin: .round, dash: dash.map { $0 * zoom }))
    }

    func fill(_ points: [CGPoint], _ color: Color) {
        context.fill(Path { $0.addLines(points.map(at)); $0.closeSubpath() }, with: .color(color))
    }

    /// The same stroke, only inside an outline.
    func inside(_ points: [CGPoint]) -> FigurePen {
        var clipped = context
        clipped.clip(to: Path { $0.addLines(points.map(at)); $0.closeSubpath() })
        return FigurePen(context: clipped, zoom: zoom)
    }

    /// A diagonally hatched area, so the error reads without color too.
    func hatch(_ points: [CGPoint], _ color: Color) {
        guard let left = points.map(\.x).min(), let right = points.map(\.x).max(), let top = points.map(\.y).min(), let bottom = points.map(\.y).max() else { return }
        let pen = inside(points), height = bottom - top
        pen.fill(points, color.opacity(0.45))
        for x in stride(from: left - height, to: right, by: 6) { pen.line([CGPoint(x: x, y: bottom), CGPoint(x: x + height, y: top)], color, width: 1.4) }
        line(points, Theme.text, width: 1.2, closed: true)
    }

    func arrow(_ from: CGPoint, _ to: CGPoint, _ color: Color, width: CGFloat = 2.5) {
        let length = hypot(to.x - from.x, to.y - from.y)
        guard length > 0.5 else { return }
        let head = min(10, length), angle = atan2(to.y - from.y, to.x - from.x)
        line([from, CGPoint(x: to.x - head * 0.8 * cos(angle), y: to.y - head * 0.8 * sin(angle))], color, width: width)
        fill([to] + [-0.45, 0.45].map { CGPoint(x: to.x - head * cos(angle + $0), y: to.y - head * sin(angle + $0)) }, color)
    }

    /// A stretch of outline with a tip at fraction `spot` of it: where the corner list is heading.
    func track(_ a: CGPoint, _ b: CGPoint, _ color: Color, at spot: CGFloat = 0.5) {
        line([a, b], color, width: 2.5)
        let length = hypot(b.x - a.x, b.y - a.y)
        guard length > 14 else { return }
        let way = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length), tip = length * spot + 6
        func at(_ along: CGFloat, _ side: CGFloat) -> CGPoint { CGPoint(x: a.x + way.x * along - way.y * side, y: a.y + way.y * along + way.x * side) }
        fill([at(tip, 0), at(tip - 12, 6), at(tip - 12, -6)], color)
    }

    func dot(_ p: CGPoint, _ color: Color, radius: CGFloat = 4.5, hollow: Bool = false) {
        let circle = Path(ellipseIn: CGRect(x: (p.x - radius) * zoom, y: (p.y - radius) * zoom, width: 2 * radius * zoom, height: 2 * radius * zoom))
        if hollow { context.stroke(circle, with: .color(color), lineWidth: 2 * zoom) } else { context.fill(circle, with: .color(color)) }
    }

    func circle(_ center: CGPoint, radius: CGFloat, _ color: Color, width: CGFloat = 1.5, fill: Color? = nil, dash: [CGFloat] = []) {
        let path = Path(ellipseIn: CGRect(x: (center.x - radius) * zoom, y: (center.y - radius) * zoom, width: 2 * radius * zoom, height: 2 * radius * zoom))
        if let fill { context.fill(path, with: .color(fill)) }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * zoom, dash: dash.map { $0 * zoom }))
    }

    /// The arc of an angle measured as on screen: zero to the right, growing downward.
    func arc(_ center: CGPoint, radius: CGFloat, from start: Double, to end: Double, _ color: Color) {
        let steps = max(Int(abs(end - start) / 4), 1)
        line((0...steps).map { i in
            let angle = (start + (end - start) * Double(i) / Double(steps)) * .pi / 180
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }, color)
    }

    func text(_ text: String, _ p: CGPoint, _ color: Color = Theme.secondary, anchor: UnitPoint = .center, strong: Bool = false, mono: Bool = false) {
        context.draw(Text(text).font(.system(size: 12 * zoom, weight: strong ? .semibold : .regular, design: mono ? .monospaced : .default))
            .foregroundStyle(color), at: at(p), anchor: anchor)
    }
}

/// A control with its name and value. The `Slider`'s `step:` would draw a tick per step.
struct FigureSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .foregroundStyle(Theme.secondary)
                .frame(minWidth: 84 * scale.figureScale, alignment: .trailing)
            Slider(value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range)
                .frame(minWidth: 90, maxWidth: 240)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            Text(text)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 52 * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .figureControls()
    }
}

extension AppLanguage {
    /// A number in the drawing and notes, as the reading's text writes it.
    func number(_ value: Double, _ digits: Int = 6) -> String {
        let text = codeNumber(value, digits).replacingOccurrences(of: "-", with: "−")
        return self == .pt ? text.replacingOccurrences(of: ".", with: ",") : text
    }

    /// The same number of places on every line of a column; zero, give or take the calculation
    /// error, comes out as "0".
    func fixed(_ value: Double, _ digits: Int) -> String {
        guard abs(value) > 1e-9 else { return "0" }
        let text = value.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(digits)))
        return text.replacingOccurrences(of: "-", with: "−")
    }

    /// A screen position as the text writes it: in Portuguese the semicolon separates what already
    /// has a comma.
    func point(_ values: [Double], _ digits: Int = 2) -> String {
        "(" + values.map { number($0, digits) }.joined(separator: self == .pt ? "; " : ", ") + ")"
    }
}

/// A number as written in TypeScript, with up to `digits` places.
func codeNumber(_ value: Double, _ digits: Int = 6) -> String {
    let text = value.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(0...digits)))
    return text == "-0" ? "0" : text
}

func codeList(_ values: [Double], _ digits: Int = 6) -> String {
    "[" + values.map { codeNumber($0, digits) }.joined(separator: ", ") + "]"
}
