import Charts
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CostFigures: String, FigureGroup {
    case accessCostCrossover = "access-cost-crossover"
    case estimateActive = "estimate-active"

    var body: some View {
        switch self {
        case .accessCostCrossover: AccessCostFigure()
        case .estimateActive: EstimateActiveFigure()
        }
    }
}

/// The pages each access reads from a table of a million rows, by the chapter's math.
nonisolated struct AccessCost: Sendable {
    static let rows = 1_000_000.0
    /// Entries per leaf of an index on an integer.
    static let entriesPerLeaf = 375.0
    /// Rows per page, and the pages the table takes up. The one with 41 was measured, interior
    /// pages included.
    static let tables: [(rowsPerPage: Int, pages: Double)] = [(10, 100_000), (41, 24_444), (200, 5_000)]
    /// What `sqlite3` read through the index on the table with 41 rows per page: the fraction of
    /// rows, in %, and the pages. The `accessCostFollowsSQLite` test measures it again on a smaller
    /// table.
    static let measured: [(percent: Double, pages: Double)] = [
        (0.1, 1_050), (0.5, 4_878), (1, 9_564), (2, 19_182), (3, 28_754), (5, 48_007), (10, 96_126), (50, 479_387),
    ]

    let rowsPerPage: Int
    var scan: Double { Self.tables.first { $0.rowsPerPage == rowsPerPage }!.pages }

    /// Two levels of descent and the leaves with the entries.
    static func covering(wanted: Double) -> Double { 2 + (wanted / entriesPerLeaf).rounded(.up) }
    /// Plus one table page per row.
    static func index(wanted: Double) -> Double { covering(wanted: wanted) + wanted }
    static func covering(_ percent: Double) -> Double { covering(wanted: rows * percent / 100) }
    static func index(_ percent: Double) -> Double { index(wanted: rows * percent / 100) }

    /// The fraction as the screen writes it: whole from 10% up, with one decimal place below that.
    /// The screen reader gets this number, not the slider's 50.11872336272722.
    static func shown(_ percent: Double) -> Double { percent < 10 ? (percent * 10).rounded() / 10 : percent.rounded() }

    /// The fraction, in %, at which the index starts reading more than the scan.
    var turning: Double { (scan - 2) / (Self.rows * (1 + 1 / Self.entriesPerLeaf)) * 100 }
}

private struct AccessCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    /// The logarithm of the fraction, in %: the ruler moves evenly along the axis.
    @State private var position = 0.0
    @State private var rowsPerPage = 41

    private static let range = -1.0...1.7
    private static let scanInk = TokenPalette.identifier
    private static let indexInk = TokenPalette.op
    private static let coveringInk = TokenPalette.string

    private var percent: Double { pow(10, photographed.map { [0, 0.7, 1.4][$0 % 3] } ?? position) }

    var body: some View {
        let cost = AccessCost(rowsPerPage: rowsPerPage)
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                FigureNote(lang.t("rows per page", "linhas por página"))
                FigurePicker(label: lang.t("Rows per page", "Linhas por página"), selection: $rowsPerPage, options: AccessCost.tables.map { ($0.rowsPerPage, "\($0.rowsPerPage)") })
            }
            chart(cost)
            slider
            verdict(cost)
        }
        .frame(maxWidth: 640)
    }

    private func chart(_ cost: AccessCost) -> some View {
        let samples = stride(from: Self.range.lowerBound, through: Self.range.upperBound, by: 0.05).map { pow(10, $0) }
        let (scanName, indexName, coveringName) = (lang.t("scan", "varredura"), lang.t("index", "índice"), lang.t("covering index", "índice que cobre"))
        return Chart {
            ForEach(samples, id: \.self) { x in
                LineMark(x: .value("%", x), y: .value("p", AccessCost.index(x)), series: .value("s", indexName)).foregroundStyle(Self.indexInk)
                LineMark(x: .value("%", x), y: .value("p", AccessCost.covering(x)), series: .value("s", coveringName)).foregroundStyle(Self.coveringInk)
            }
            RuleMark(y: .value("p", cost.scan)).foregroundStyle(Self.scanInk).lineStyle(StrokeStyle(lineWidth: 2.5))
                .annotation(position: .top, alignment: .leading, spacing: 2) { name(scanName, Self.scanInk) }
            if rowsPerPage == 41 {
                ForEach(AccessCost.measured, id: \.percent) { point in
                    PointMark(x: .value("%", point.percent), y: .value("p", point.pages)).foregroundStyle(Self.indexInk).symbolSize(34)
                }
            }
            RuleMark(x: .value("%", cost.turning))
                .foregroundStyle(Theme.tertiary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            RuleMark(x: .value("%", percent)).foregroundStyle(Theme.text.opacity(0.75)).lineStyle(StrokeStyle(lineWidth: 1.5))
            ForEach([cost.scan, AccessCost.index(percent), AccessCost.covering(percent)], id: \.self) { pages in
                PointMark(x: .value("%", percent), y: .value("p", pages)).foregroundStyle(Theme.text).symbolSize(46)
            }
            PointMark(x: .value("%", 22), y: .value("p", AccessCost.index(22))).opacity(0)
                .annotation(position: .topLeading, spacing: 0) { name(indexName, Self.indexInk) }
            PointMark(x: .value("%", 22), y: .value("p", AccessCost.covering(22))).opacity(0)
                .annotation(position: .topLeading, spacing: 2) { name(coveringName, Self.coveringInk) }
        }
        .chartXScale(domain: 0.1...50, type: .log)
        .chartYScale(domain: 1...1_000_000, type: .log)
        .chartXAxis {
            AxisMarks(values: [0.1, 1, 10, 50]) { value in
                AxisGridLine()
                AxisValueLabel { Text(share(value.as(Double.self) ?? 0)).font(axisFont).foregroundStyle(Theme.secondary) }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [1, 100, 10_000, 1_000_000]) { value in
                AxisGridLine()
                AxisValueLabel { Text(lang.number(Int(value.as(Double.self) ?? 0))).font(axisFont).foregroundStyle(Theme.secondary) }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { box in
                Rectangle().fill(.clear).contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    guard let plot = proxy.plotFrame, let x: Double = proxy.value(atX: drag.location.x - box[plot].minX), x > 0 else { return }
                    position = min(max(log10(x), Self.range.lowerBound), Self.range.upperBound)
                })
            }
        }
        .frame(height: 250 * scale.figureScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Pages read by each access, for each fraction of the rows", "Páginas lidas por cada acesso, para cada fração das linhas"))
    }

    private var axisFont: Font { Theme.scaled(11, scale: scale, maxFactor: 1.4) }

    private func name(_ text: String, _ tint: Color) -> some View {
        Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
    }

    private var slider: some View {
        HStack(spacing: 10) {
            FigureNote(lang.t("rows wanted", "linhas que a consulta quer"))
            LogSlider(label: lang.t("Rows wanted", "Linhas que a consulta quer"), value: AccessCost.shown(percent), text: share(percent), exponent: $position, range: Self.range)
                .frame(minWidth: 90, maxWidth: 260)
            Text(share(percent))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.text)
                .fixedSize()
                .frame(minWidth: 40 * scale.figureScale, alignment: .trailing)
        }
    }

    private func verdict(_ cost: AccessCost) -> some View {
        let index = AccessCost.index(percent), covering = AccessCost.covering(percent)
        let wins = index < cost.scan
        let times = wins ? cost.scan / index : index / cost.scan
        let ratio = times.formatted(.number.precision(.fractionLength(times < 10 ? 1 : 0)).locale(lang.locale))
        return VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 18) {
                FigureCount(value: pages(index), name: lang.t("index", "índice"), tint: Self.indexInk)
                FigureCount(value: pages(cost.scan), name: lang.t("scan", "varredura"), tint: Self.scanInk)
                FigureCount(value: pages(covering), name: lang.t("covering index", "índice que cobre"), tint: Self.coveringInk)
            }
            FigureNote(wins
                ? lang.t("The index wins: the scan reads \(ratio) times more.", "O índice ganha: a varredura lê \(ratio) vezes mais.")
                : lang.t("The scan wins: the index reads \(ratio) times more.", "A varredura ganha: o índice lê \(ratio) vezes mais."),
                color: Theme.text, lines: .center)
            FigureNote(lang.t("The turn is at **\(share(cost.turning))**, about one row in every \(rowsPerPage).\(rowsPerPage == 41 ? " The dots are what `sqlite3` read." : "")",
                              "A virada fica em **\(share(cost.turning))**, perto de uma linha em cada \(rowsPerPage).\(rowsPerPage == 41 ? " Os pontos são o que o `sqlite3` leu." : "")"), lines: .center)
        }
    }

    private func pages(_ value: Double) -> String { lang.number(Int(value.rounded())) }
    private func share(_ percent: Double) -> String {
        percent.formatted(.number.precision(.fractionLength(percent < 10 && percent != percent.rounded() ? 1 : 0)).locale(lang.locale)) + "%"
    }
}

/// How many rows each statistic expects from `active = 1` and from `active = 0`, and the access that follows.
nonisolated struct ActiveEstimate: Sendable {
    enum Knowledge: CaseIterable, Sendable { case nothing, average, common }

    static let rows = 200_000
    static let real = [198_000, 2_000]
    /// The pages each access read in `sqlite3`: through the index, for each value, and scanning.
    static let indexPages = [5_210, 2_022]
    static let scanPages = 4_777

    let knowledge: Knowledge

    /// Without statistics, SQLite assumes 10 rows per value. PostgreSQL's came from an `EXPLAIN` in
    /// version 18, which estimates by sampling: that's why it isn't the exact count.
    var expected: [Int] {
        switch knowledge {
        case .nothing: [10, 10]
        case .average: [100_000, 100_000]
        case .common: [198_087, 1_913]
        }
    }

    /// Whether the plan uses the index for each value.
    var usesIndex: [Bool] { knowledge == .common ? [false, true] : [true, true] }
}

private struct EstimateActiveFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var chosen = ActiveEstimate.Knowledge.average

    private static let real = TokenPalette.identifier
    private static let guess = Theme.warn

    private var knowledge: ActiveEstimate.Knowledge { photographed.map { ActiveEstimate.Knowledge.allCases[$0 % 3] } ?? chosen }

    var body: some View {
        let estimate = ActiveEstimate(knowledge: knowledge)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Statistics", "Estatística"), selection: $chosen, options: [
                (.nothing, lang.t("none", "nenhuma")),
                (.average, lang.t("average per value", "média por valor")),
                (.common, lang.t("count per value", "contagem por valor")),
            ])
            VStack(spacing: 16) {
                ForEach(0..<2, id: \.self) { value(1 - $0, estimate, at: $0) }
            }
            .animation(still ? nil : .smooth(duration: 0.45), value: chosen)
            HStack(spacing: 16) {
                key(Self.real, dashed: false, lang.t("rows there are", "linhas que existem"))
                key(Self.guess, dashed: true, lang.t("rows expected", "linhas esperadas"))
            }
            FigureNote(note(knowledge), reserving: ActiveEstimate.Knowledge.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .frame(maxWidth: 600)
    }

    private func value(_ active: Int, _ estimate: ActiveEstimate, at i: Int) -> some View {
        let real = ActiveEstimate.real[i], expected = estimate.expected[i]
        let index = estimate.usesIndex[i]
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FigureTitle("active = \(active)", mono: true)
                Spacer(minLength: 4)
                FigureTag(text: index ? lang.t("index", "índice") : lang.t("scan", "varredura"), tint: index ? PagePalette.color(.indexLeaf) : Self.real)
                FigureNote(lang.t("\(lang.number(index ? ActiveEstimate.indexPages[i] : ActiveEstimate.scanPages)) pages",
                                  "\(lang.number(index ? ActiveEstimate.indexPages[i] : ActiveEstimate.scanPages)) páginas"))
            }
            GeometryReader { box in
                let width = box.size.width
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                ZStack(alignment: .leading) {
                    shape.fill(Theme.fill)
                    shape.fill(Self.real.opacity(0.4)).frame(width: max(width * share(real), 3))
                    Line().stroke(Self.guess, style: StrokeStyle(lineWidth: 2.5, dash: [5, 3]))
                        .frame(width: 3)
                        .offset(x: min(max(width * share(expected) - 1.5, 0), width - 3))
                }
            }
            .frame(height: 26 * scale.figureScale)
            HStack {
                number(real, Self.real)
                Spacer(minLength: 4)
                number(expected, Self.guess)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("active = \(active)")
        .accessibilityValue(lang.t("\(real) rows, \(expected) expected, \(index ? "index" : "scan")", "\(real) linhas, \(expected) esperadas, \(index ? "índice" : "varredura")"))
    }

    private func share(_ rows: Int) -> CGFloat { CGFloat(rows) / CGFloat(ActiveEstimate.rows) }

    private func number(_ rows: Int, _ tint: Color) -> some View {
        Text(lang.many(rows, "row", "rows", "linha", "linhas"))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
            .foregroundStyle(tint)
            .contentTransition(.numericText())
    }

    private func key(_ tint: Color, dashed: Bool, _ text: String) -> some View {
        HStack(spacing: 6) {
            if dashed {
                Line().stroke(tint, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3])).frame(width: 3, height: 14)
            } else {
                RoundedRectangle(cornerRadius: 3).fill(tint.opacity(0.4)).frame(width: 16, height: 10)
            }
            FigureNote(text)
        }
    }

    private func note(_ knowledge: ActiveEstimate.Knowledge) -> String {
        switch knowledge {
        case .nothing:
            lang.t("Without `ANALYZE`, SQLite expects 10 rows from any value and uses the index for both.",
                   "Sem `ANALYZE`, o SQLite espera 10 linhas de qualquer valor e usa o índice nos dois.")
        case .average:
            lang.t("`sqlite_stat1` keeps the average: 200,000 rows for 2 values, 100,000 for each. The two look the same, and SQLite still uses the index for both.",
                   "A `sqlite_stat1` guarda a média: 200.000 linhas para 2 valores, 100.000 em cada. Os dois parecem iguais, e o SQLite continua no índice nos dois.")
        case .common:
            lang.t("PostgreSQL counts the most common values in a sample. It scans for 1 and uses the index for 0, the right choice in both.",
                   "O PostgreSQL conta os valores mais comuns numa amostra. Ele varre no 1 e usa o índice no 0, a escolha certa nos dois.")
        }
    }
}

/// A vertical stroke, so it can be dashed.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
