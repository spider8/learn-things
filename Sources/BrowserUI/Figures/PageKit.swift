import LearnCore
import LearnUI
import SwiftUI

// What the box, line, paint, and address figures share: the white paper the page comes out on, with
// the colors its CSS asks for, text on the baseline, dimension lines, and controls.

/// The four layers of a box, in the colors of browser developer tools.
enum BoxInk {
    static let margin = TokenPalette.number
    static let border = TokenPalette.keyword
    static let padding = TokenPalette.string
    static let content = TokenPalette.identifier
}

/// Draws with the width the figure has.
struct FigureWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

/// Where a piece sits on a `PageBoard`: which of its points lands on which point of the drawing.
private struct PagePin: LayoutValueKey {
    struct Value: Equatable {
        var point = CGPoint.zero
        var anchor = UnitPoint.topLeading
        var baseline = false
    }

    static let defaultValue = Value()
}

extension View {
    /// - anchor: the point of the piece that lands on `x`, `y`. - baseline: `y` is the text's baseline.
    func pinned(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading, baseline: Bool = false) -> some View {
        layoutValue(key: PagePin.self, value: .init(point: CGPoint(x: x, y: y), anchor: anchor, baseline: baseline))
    }

    /// A rectangle of the drawing.
    func pinned(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).pinned(rect.minX, rect.minY)
    }
}

/// A fixed-size area where each piece states its place. Changing the place animates the piece there.
struct PageBoard: Layout {
    let size: CGSize

    init(_ width: CGFloat, _ height: CGFloat) { size = CGSize(width: max(width, 0), height: max(height, 0)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let pin = view[PagePin.self]
            let own = view.dimensions(in: .unspecified)
            let up = pin.baseline ? own[VerticalAlignment.firstTextBaseline] : own.height * pin.anchor.y
            view.place(at: CGPoint(x: bounds.minX + pin.point.x - own.width * pin.anchor.x, y: bounds.minY + pin.point.y - up),
                       proposal: .unspecified)
        }
    }
}

extension View {
    /// The page's paper: white in both appearances, with the colors inside in their light version.
    func pagePaper(radius: CGFloat = Theme.rowRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(.white, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.black.opacity(0.22)))
            .environment(\.colorScheme, .light)
    }
}

/// A piece of the page's text, in real Times. Place it with `pinned(x, y, baseline: true)`.
struct PageText: View {
    let text: String
    let size: CGFloat
    var bold = false
    var color = Color.black

    var body: some View {
        Text(verbatim: text)
            .font(.custom(bold ? "Times-Bold" : "Times-Roman", fixedSize: size))
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// A text of the figure: a measurement, the name of a piece, a label.
struct PageLabel: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.secondary
    var size: CGFloat = 11
    var strong = false
    var mono = false

    init(_ text: String, color: Color = Theme.secondary, size: CGFloat = 11, strong: Bool = false, mono: Bool = false) {
        self.text = text
        self.color = color
        self.size = size
        self.strong = strong
        self.mono = mono
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: strong ? .semibold : .regular, design: mono ? .monospaced : .default).monospacedDigit())
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// Diagonal strokes: what is empty space, not ink.
struct PageHatch: Shape {
    var gap: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard rect.width > 0, rect.height > 0 else { return }
            var x = rect.minX - rect.height
            while x < rect.maxX {
                // The stroke starts and ends on the rectangle's edge, with no need for clipping.
                let start = max(x, rect.minX), end = min(x + rect.height, rect.maxX)
                if end > start {
                    path.move(to: CGPoint(x: start, y: rect.maxY - (start - x)))
                    path.addLine(to: CGPoint(x: end, y: rect.maxY - (end - x)))
                }
                x += gap
            }
        }
    }
}

/// A dimension line: the line with a tick at each end.
struct PageSpan: Shape {
    var axis = Axis.horizontal
    var tick: CGFloat = 4

    func path(in rect: CGRect) -> Path {
        Path { path in
            if axis == .horizontal {
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
                for x in [rect.minX, rect.maxX] {
                    path.move(to: CGPoint(x: x, y: rect.midY - tick))
                    path.addLine(to: CGPoint(x: x, y: rect.midY + tick))
                }
            } else {
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                for y in [rect.minY, rect.maxY] {
                    path.move(to: CGPoint(x: rect.midX - tick, y: y))
                    path.addLine(to: CGPoint(x: rect.midX + tick, y: y))
                }
            }
        }
    }
}

/// A control with its name and value, in the color of what it changes in the drawing.
struct PageKnob: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step = 1.0
    let text: String
    var tint = Theme.secondary

    var body: some View {
        HStack(spacing: 9) {
            Text(verbatim: label)
                .fontDesign(.monospaced)
                .foregroundStyle(tint)
                .fixedSize()
                .frame(minWidth: 62 * scale.figureScale, alignment: .trailing)
            // The Slider's `step:` would draw one mark per step.
            Slider(value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range)
                .frame(minWidth: 70, maxWidth: 230)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            Text(verbatim: text)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(minWidth: 40 * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .figureControls()
    }
}

/// A sum with each term in the color of what it measures.
struct PageSum: View {
    @Environment(\.textScale) private var scale
    let terms: [(text: String, color: Color?)]

    var body: some View {
        Text(terms.reduce(into: AttributedString()) { sum, term in
            var piece = AttributedString(term.text)
            piece.foregroundColor = term.color ?? Theme.secondary
            if term.color != nil { piece.inlinePresentationIntent = .stronglyEmphasized }
            sum += piece
        })
        .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension AppLanguage {
    /// A measurement in pixels as the text writes it: up to `digits` decimal places, with a true minus sign.
    func pixels(_ value: Double, _ digits: Int = 2) -> String {
        let text = value.formatted(.number.locale(Locale(identifier: self == .pt ? "pt_BR" : "en_US")).grouping(.never).precision(.fractionLength(0...digits)))
        return text == "-0" ? "0" : text.replacingOccurrences(of: "-", with: "−")
    }
}

/// A text in 16 px Times with the width the engine measures for each word, together with the space
/// that follows it. The test measures everything again in the engine.
struct MeasuredText {
    typealias Word = (text: String, width: Double)

    let words: [Word]
    static let space = 4.0

    init(_ text: String, _ widths: [Double]) {
        words = zip(text.split(separator: " ").map(String.init), widths).map { ($0, $1) }
        assert(words.count == widths.count && text.split(separator: " ").count == widths.count)
    }

    /// The kerning between the `A` and the space leaves the `TA` at the end of the line at 19.18, not 20.05.
    static let hanging = MeasuredText("TA TA TA", [23.1796875, 23.1796875, 20.0546875])

    static func paragraph(_ lang: AppLanguage) -> MeasuredText {
        lang == .pt
            ? MeasuredText("O navegador enche uma linha de cada vez. Quando a palavra seguinte não cabe, ela desce inteira, e o buraco que fica para trás ninguém volta para consertar.",
                           [15.5546875, 70.6328125, 41.3046875, 31.546875, 35.9921875, 19.1015625, 33.3046875, 30.203125, 54.65625, 11.1015625, 51.078125, 57.3203125, 27.1015625, 37.3046875, 22.6484375, 39.53125, 48.8671875, 11.1015625, 12, 47.53125, 27.1015625, 27.1015625, 31.53125, 27.1015625, 59.9921875, 35.9921875, 31.53125, 61.7578125])
            : MeasuredText("The line above fills up first and the long word moves whole to the line below it, leaving a hole that nobody comes back to mend.",
                           [28.875, 27.9921875, 42.203125, 28.015625, 20, 28.8984375, 27.1015625, 23.546875, 32.4453125, 36.8828125, 45.7734375, 43.1015625, 16.4453125, 23.546875, 27.9921875, 43.1015625, 16.890625, 51.09375, 11.1015625, 31.546875, 27.9921875, 52, 44.875, 34.203125, 16.4453125, 39.546875])
    }

    struct Line {
        /// The word indices.
        let range: Range<Int>
        /// Without the hanging space at the end.
        let width: Double
    }

    private func line(_ range: Range<Int>) -> Line {
        let total = words[range].reduce(0) { $0 + $1.width }
        return Line(range: range, width: total - (range.upperBound < words.count ? Self.space : 0))
    }

    /// The cutoff at 1/64 of a pixel is the layout's.
    private func fits(_ width: Double, _ limit: Double) -> Bool { (width * 64 + 1e-7).rounded(.down) / 64 <= limit }

    /// Greedy: the next word goes in if it fits, and opens a new line if not.
    func greedy(_ limit: Double) -> [Line] {
        var lines: [Line] = [], start = 0
        for index in words.indices where index > start && !fits(line(start..<index + 1).width, limit) {
            lines.append(line(start..<index))
            start = index
        }
        return lines + [line(start..<words.count)]
    }

    /// The cheapest set of lines: from back to front, the best way to break what is left starting
    /// at each word.
    func best(_ limit: Double) -> [Line] {
        var cost = Array(repeating: Double.infinity, count: words.count) + [0]
        var next = Array(repeating: words.count, count: words.count)
        for start in words.indices.reversed() {
            for end in start + 1...words.count {
                let candidate = line(start..<end)
                if end > start + 1, !fits(candidate.width, limit) { break }
                let price = Self.price(candidate, limit, last: end == words.count) + cost[end]
                if price < cost[start] {
                    cost[start] = price
                    next[start] = end
                }
            }
        }
        var lines: [Line] = [], start = 0
        while start < words.count {
            lines.append(line(start..<next[start]))
            start = next[start]
        }
        return lines
    }

    /// The square of the leftover space; the last line doesn't pay.
    static func price(_ line: Line, _ limit: Double, last: Bool) -> Double {
        last ? 0 : pow(max(limit - line.width, 0), 2)
    }

    static func price(_ lines: [Line], _ limit: Double) -> Double {
        lines.dropLast().reduce(0) { $0 + price($1, limit, last: false) }
    }
}
