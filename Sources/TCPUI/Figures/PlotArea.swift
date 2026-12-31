import LearnUI
import SwiftUI

/// Where each value falls in the drawing, and the way back for what is dragged.
struct PlotScale {
    /// Dragging a point is measured on the chart, not on the moving point.
    static let space = "plot"

    let size: CGSize
    let x: ClosedRange<Double>
    let y: ClosedRange<Double>

    func callAsFunction(_ vx: Double, _ vy: Double) -> CGPoint {
        CGPoint(x: size.width * (vx - x.lowerBound) / (x.upperBound - x.lowerBound),
                y: size.height * (1 - (vy - y.lowerBound) / (y.upperBound - y.lowerBound)))
    }

    func value(at point: CGPoint) -> (x: Double, y: Double) {
        let vx = x.lowerBound + point.x / size.width * (x.upperBound - x.lowerBound)
        let vy = y.lowerBound + (1 - point.y / size.height) * (y.upperBound - y.lowerBound)
        return (min(max(vx, x.lowerBound), x.upperBound), min(max(vy, y.lowerBound), y.upperBound))
    }

    func line(_ points: [(Double, Double)]) -> Path {
        Path { path in path.addLines(points.map { self($0.0, $0.1) }) }
    }

    /// The step line: the value holds from the start to the end of each interval.
    func steps(_ values: [Double], from start: Double = 0) -> Path {
        line(values.enumerated().flatMap { [(start + Double($0), $1), (start + Double($0) + 1, $1)] })
    }

    func area(_ top: [(Double, Double)], down: [(Double, Double)]) -> Path {
        Path { path in
            path.addLines((top + down.reversed()).map { self($0.0, $0.1) })
            path.closeSubpath()
        }
    }
}

/// A chart with axes: the grid and the numbers live here, and the content only draws with the scale.
struct PlotArea<Content: View>: View {
    @Environment(\.textScale) private var scale
    let x: ClosedRange<Double>
    let y: ClosedRange<Double>
    var xTicks: [Double]
    var yTicks: [Double]
    let xTitle: String
    let yTitle: String
    var height: CGFloat = 190
    var gutter: CGFloat = 34
    var format: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0...1))) }
    @ViewBuilder let content: (PlotScale) -> Content

    var body: some View {
        let s = scale.figureScale
        VStack(alignment: .leading, spacing: 4 * s) {
            label(yTitle)
            HStack(alignment: .top, spacing: 5 * s) {
                GeometryReader { proxy in
                    let plot = PlotScale(size: proxy.size, x: x, y: y)
                    ForEach(yTicks, id: \.self) { tick in
                        label(format(tick)).frame(width: gutter * s, alignment: .trailing)
                            .position(x: gutter * s / 2, y: plot(x.lowerBound, tick).y)
                    }
                }
                .frame(width: gutter * s, height: height * s)
                VStack(spacing: 3 * s) {
                    GeometryReader { proxy in
                        let plot = PlotScale(size: proxy.size, x: x, y: y)
                        Path { path in
                            for tick in yTicks {
                                path.move(to: plot(x.lowerBound, tick))
                                path.addLine(to: plot(x.upperBound, tick))
                            }
                        }
                        .stroke(Theme.hairline, lineWidth: 1)
                        content(plot)
                    }
                    .coordinateSpace(.named(PlotScale.space))
                    .frame(height: height * s)
                    GeometryReader { proxy in
                        let plot = PlotScale(size: proxy.size, x: x, y: y)
                        ForEach(xTicks, id: \.self) { tick in
                            label(format(tick)).position(x: plot(tick, y.lowerBound).x, y: 7 * s)
                        }
                    }
                    .frame(height: 14 * s)
                }
            }
            label(xTitle).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.trailing, 10 * s)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
            .monospacedDigit()
            .foregroundStyle(Theme.secondary)
            .fixedSize()
    }
}

/// A chart line with its name above the tip.
struct PlotDot: View {
    let tint: Color
    var side: CGFloat = 10
    var hollow = false

    var body: some View {
        Circle().fill(hollow ? Theme.panel : tint)
            .overlay(Circle().strokeBorder(tint, lineWidth: hollow ? 2 : 0))
            .frame(width: side, height: side)
    }
}
