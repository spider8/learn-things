import Charts
import LearnCore
import LearnUI
import SwiftUI

/// Curvas de custo que se cruzam, com um cursor que se arrasta sobre elas.
struct CurveChart: View {
    struct Curve: Identifiable {
        let name: String
        let tint: Color
        let points: [(x: Double, y: Double)]
        /// Onde o nome da curva fica, e de que lado dela.
        let labelAt: Double
        var side = AnnotationPosition.top
        /// O tracejado de uma curva de comparação.
        var dashed = false
        var id: String { name }

        func value(at x: Double) -> Double {
            let next = min(max(points.firstIndex { $0.x >= x } ?? points.count - 1, 1), points.count - 1)
            let a = points[next - 1], b = points[next]
            return a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
        }
    }

    /// Uma posição fixa no eixo horizontal, com o nome em cima.
    struct Mark: Identifiable {
        let x: Double
        let name: String
        let tint: Color
        var side = Alignment.center
        var id: String { name }
    }

    @Environment(\.textScale) private var scale
    let curves: [Curve]
    var marks: [Mark] = []
    @Binding var cursor: Double
    let cursorName: String
    let x: ClosedRange<Double>
    let y: ClosedRange<Double>
    let ticks: (x: [Double], y: [Double])
    let format: (x: (Double) -> String, y: (Double) -> String)
    let titles: (x: String, y: String)
    var logarithmic = (x: true, y: false)
    var height: CGFloat = 240
    let summary: String

    private var axis: Font { Theme.scaled(11, scale: scale, maxFactor: 1.4) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titles.y).font(axis).foregroundStyle(Theme.secondary).padding(.leading, 2)
            chart
            Text(titles.x).font(axis).foregroundStyle(Theme.secondary).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityValue("\(cursorName): \(format.x(cursor))")
        .accessibilityAdjustableAction { direction in
            let up = direction == .increment, span = x.upperBound - x.lowerBound
            cursor = min(max(logarithmic.x ? cursor * (up ? 1.25 : 0.8) : cursor + (up ? span : -span) / 20, x.lowerBound), x.upperBound)
        }
    }

    private var chart: some View {
        Chart {
            ForEach(curves) { curve in
                ForEach(curve.points, id: \.x) { point in
                    LineMark(x: .value("x", point.x), y: .value("y", point.y), series: .value("s", curve.name))
                }
                .foregroundStyle(curve.tint)
                .lineStyle(StrokeStyle(lineWidth: curve.dashed ? 1.5 : 2.5, dash: curve.dashed ? [4, 4] : []))
                PointMark(x: .value("x", curve.labelAt), y: .value("y", curve.value(at: curve.labelAt))).opacity(0)
                    .annotation(position: curve.side, spacing: 3) { name(curve.name, curve.tint) }
            }
            ForEach(marks) { mark in
                RuleMark(x: .value("x", mark.x)).foregroundStyle(mark.tint).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .annotation(position: .top, alignment: mark.side, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) { name(mark.name, mark.tint) }
            }
            RuleMark(x: .value("x", cursor)).foregroundStyle(AccessInk.now).lineStyle(StrokeStyle(lineWidth: 2))
            ForEach(curves) { curve in
                let lowest = curve.id == winner?.id
                PointMark(x: .value("x", cursor), y: .value("y", curve.value(at: cursor)))
                    .foregroundStyle(lowest ? curve.tint : Theme.tertiary)
                    .symbolSize(lowest ? 110 : 40)
            }
        }
        .chartXScale(domain: x, type: logarithmic.x ? .log : .linear)
        .chartYScale(domain: y, type: logarithmic.y ? .log : .linear)
        .chartXAxis {
            AxisMarks(values: ticks.x) { value in
                AxisGridLine()
                AxisValueLabel { Text(format.x(value.as(Double.self) ?? 0)).font(axis).foregroundStyle(Theme.secondary) }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: ticks.y) { value in
                AxisGridLine()
                AxisValueLabel { Text(format.y(value.as(Double.self) ?? 0)).font(axis).foregroundStyle(Theme.secondary) }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { box in
                Rectangle().fill(.clear).contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    guard let plot = proxy.plotFrame, let at: Double = proxy.value(atX: drag.location.x - box[plot].minX), at > 0 else { return }
                    cursor = min(max(at, x.lowerBound), x.upperBound)
                })
            }
        }
        .frame(height: height * scale.figureScale)
        .padding(.top, marks.isEmpty ? 0 : 18 * scale.figureScale)
    }

    /// A curva mais baixa no cursor.
    var winner: Curve? { curves.filter { !$0.dashed }.min { $0.value(at: cursor) < $1.value(at: cursor) } }

    private func name(_ text: String, _ tint: Color) -> some View {
        Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
    }
}

/// Uma régua com o nome e o valor.
struct ValueSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let text: String
    /// Anda por igual na escala logarítmica.
    var logarithmic = false

    var body: some View {
        HStack(spacing: 10) {
            FigureNote(label).fixedSize()
            Slider(value: Binding { logarithmic ? log10(value) : value } set: { value = logarithmic ? pow(10, $0) : $0 },
                   in: logarithmic ? log10(range.lowerBound)...log10(range.upperBound) : range)
                .figureControls()
                .labelsHidden()
                .frame(minWidth: 90, maxWidth: 260 * scale.figureScale)
                .spoken(label, text) { up in
                    let low = logarithmic ? log10(range.lowerBound) : range.lowerBound, high = logarithmic ? log10(range.upperBound) : range.upperBound
                    // Os valores inteiros arredondam o que recebem: um passo menor que 1 não sairia do lugar.
                    let step = !logarithmic && high - low > 2 ? max(1, (high - low) / 20) : (high - low) / 20
                    let next = min(max((logarithmic ? log10(value) : value) + (up ? step : -step), low), high)
                    value = logarithmic ? pow(10, next) : next
                }
            Text(text)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(AccessInk.now)
                .frame(minWidth: 52 * scale.figureScale, alignment: .leading)
                .fixedSize()
        }
    }
}
