import Charts
import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Chamadas de regra para analisar ((…(1)…))": quantas chamadas a regra `expr` faz com e sem
/// o cache do packrat, em escala logarítmica.
struct PackratDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var points: [PackratPoint] = []
    @State private var depth = 8

    static let naiveColor = Color.adaptive(dark: 0xE0903C, light: 0x9A5800)
    static let memoColor = Color.adaptive(dark: 0x6FA0F5, light: 0x1F5FBF)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let controls = room < 560
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 12))
            controls {
                HStack(spacing: 12) {
                    LabelText(app.t("nested parentheses", "parênteses aninhados"), tracking: 1).fixedSize()
                    Slider(value: Binding(get: { Double(depth) }, set: { depth = Int($0.rounded()) }), in: 1...12, step: 1)
                        .frame(minWidth: 120, maxWidth: 320 * scale)
                        .accessibilityLabel(app.t("Nested parentheses", "Parênteses aninhados"))
                        .accessibilityValue("\(depth)")
                }
                if let point {
                    Text(point.src)
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: 4))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .controlSize(.demo(scale))

            if let point {
                FlowLayout(spacing: room < 560 ? 16 : 24) {
                    Readout(title: app.t("Without memoization", "Sem memoização"), swatch: Self.naiveColor, value: point.naive, unit: app.t(" calls", " chamadas"))
                    Readout(title: app.t("With packrat", "Com packrat"), swatch: Self.memoColor, value: point.memo, unit: app.t(" calls", " chamadas"))
                    Readout(title: app.t("Ratio", "Razão"), value: point.ratio, unit: "×")
                }
                PackratChart(points: points, depth: $depth)
            }
        }
        .task {
            // Sem cache, a profundidade 12 faz mais de 3 milhões de chamadas: mede uma vez só.
            if points.isEmpty { points = app.engine.packratCalls() }
        }
    }

    private var point: PackratPoint? { points.first { $0.depth == depth } }
}

private struct Readout: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    var swatch: Color?
    let value: Int
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let swatch {
                    Rectangle().fill(swatch).frame(width: 14 * scale, height: 2 * scale)
                }
                LabelText(title, tracking: 1)
            }
            Text("\(Text(value.formatted(.number.locale(app.language.locale))).font(.system(size: 20 * scale, weight: .bold, design: .monospaced)).foregroundStyle(Theme.text))\(Text(unit).font(.system(size: 11 * scale, design: .monospaced)).foregroundStyle(Theme.secondary))")
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(minWidth: 120 * scale, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct PackratChart: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let points: [PackratPoint]
    @Binding var depth: Int

    private static let decades = (0...7).map { pow(10, Double($0)) }

    private var decadeLabels: [String] {
        switch app.language {
        case .en: ["1", "10", "100", "1k", "10k", "100k", "1M", "10M"]
        case .pt: ["1", "10", "100", "1 mil", "10 mil", "100 mil", "1 mi", "10 mi"]
        }
    }

    var body: some View {
        let levelsLabel = app.t("Levels", "Níveis")
        let callsLabel = app.t("Calls", "Chamadas")
        let trailingPad = (app.language == .en ? 144 : 124) * scale
        Chart {
            // Linhas de grade só sobre a faixa dos dados, deixando livre o espaço dos rótulos.
            ForEach(Self.decades, id: \.self) { v in
                RuleMark(xStart: .value(levelsLabel, 1), xEnd: .value(levelsLabel, 12), y: .value(callsLabel, v))
                    .foregroundStyle(Theme.hairline)
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            RuleMark(x: .value(levelsLabel, depth))
                .foregroundStyle(Theme.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            series(app.t("without memoization", "sem memoização"), color: PackratDemo.naiveColor, calls: \.naive)
            series(app.t("with packrat", "com packrat"), color: PackratDemo.memoColor, calls: \.memo)
        }
        .chartXScale(domain: 1...12, range: .plotDimension(startPadding: 6, endPadding: trailingPad))
        .chartYScale(domain: 1...10_000_000, type: .log)
        .chartXAxis {
            AxisMarks(values: Array(1...12)) {
                AxisValueLabel(anchor: .top, collisionResolution: .disabled).font(.system(size: 11 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Self.decades) { value in
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(decadeLabels[Int(log10(v).rounded())])
                    }
                }
                .font(.system(size: 11 * scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            }
        }
        .chartXAxisLabel(position: .bottom, alignment: .center) {
            Text(app.t("levels of nested parentheses", "níveis de parênteses aninhados"))
                .font(.system(size: 11 * scale, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.prose)
                .padding(.trailing, trailingPad)
        }
        .chartLegend(.hidden)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let location) = phase { pick(location, proxy: proxy, geo: geo) }
                    }
                    .gesture(SpatialTapGesture().onEnded { pick($0.location, proxy: proxy, geo: geo) })
                    .help(tooltip)
            }
        }
        .frame(height: pane.height(0.38, atLeast: 270, upTo: 460))
        .accessibilityLabel(app.t(
            "Log-scale chart: calls without memoization triple at each level of parentheses; with packrat they grow by two calls per level.",
            "Gráfico em escala logarítmica: o número de chamadas sem memoização triplica a cada nível de parênteses; com packrat cresce duas chamadas por nível."
        ))
    }

    @ChartContentBuilder
    private func series(_ name: String, color: Color, calls: KeyPath<PackratPoint, Int>) -> some ChartContent {
        let levelsLabel = app.t("Levels", "Níveis")
        let callsLabel = app.t("Calls", "Chamadas")
        let seriesLabel = app.t("Series", "Série")
        ForEach(points) { p in
            let y = p[keyPath: calls]
            // Qualificado: o editor de código tem o seu próprio LineMark.
            Charts.LineMark(x: .value(levelsLabel, p.depth), y: .value(callsLabel, y), series: .value(seriesLabel, name))
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: .round))
            PointMark(x: .value(levelsLabel, p.depth), y: .value(callsLabel, y))
                .symbol {
                    let size = (p.depth == depth ? 12 : 8) * scale
                    Circle()
                        .fill(color)
                        .overlay(Circle().strokeBorder(Theme.node, lineWidth: 2))
                        .frame(width: size + 4, height: size + 4)
                }
                .annotation(position: .trailing, alignment: .leading, spacing: 8) {
                    if p.depth == points.last?.depth {
                        Text(name)
                            .font(.system(size: 11 * scale, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                    }
                }
        }
    }

    private var tooltip: String {
        guard let p = points.first(where: { $0.depth == depth }) else { return "" }
        let naive = p.naive.formatted(.number.locale(app.language.locale))
        return app.t(
            "\(p.depth) \(p.depth == 1 ? "level" : "levels"): \(naive) calls without memoization, \(p.memo) with packrat",
            "\(p.depth) \(p.depth == 1 ? "nível" : "níveis"): \(naive) chamadas sem memoização, \(p.memo) com packrat"
        )
    }

    private func pick(_ location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) {
        guard let anchor = proxy.plotFrame else { return }
        let plot = geo[anchor]
        guard plot.minY...plot.maxY ~= location.y, let x: Double = proxy.value(atX: location.x - plot.minX) else { return }
        let d = min(12, max(1, Int(x.rounded())))
        if d != depth { depth = d }
    }
}
