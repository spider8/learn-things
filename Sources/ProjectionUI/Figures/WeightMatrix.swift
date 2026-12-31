import LearnCore
import LearnUI
import SwiftUI

/// A table of weights with the calculation spelled out: each column is an arrow, times its
/// coordinate, and the sum comes out on the right.
struct WeightMatrix: View {
    struct Column {
        let name: String
        let ink: Color
        let weights: [Double]
        let input: Double
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let columns: [Column]
    /// Each row's name, which repeats in the sums' row.
    let rows: [String]
    /// The color of each row's name, when the rows are arrows.
    var rowInks: [Color] = []
    /// The column the learner just changed.
    var lit: Int?
    /// The largest text of a cell and of a sum: the table starts at their width.
    var widest = ("−51,96", "= −103,92")
    var write: ((Double) -> String)?

    var body: some View {
        // In a narrow column the font shrinks before the table goes past the edge.
        ViewThatFits(in: .horizontal) {
            table(13.5)
            table(12)
            table(10.5)
        }
    }

    private func table(_ size: CGFloat) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 0) {
            GridRow {
                empty
                ForEach(columns.indices, id: \.self) { cell(columns[$0].name, $0, columns[$0].ink, strong: true, top: true) }
                empty
            }
            ForEach(rows.indices, id: \.self) { row in
                GridRow {
                    title(row)
                    ForEach(columns.indices, id: \.self) { cell(write?(columns[$0].weights[row]) ?? lang.number(columns[$0].weights[row], 2), $0, Theme.text) }
                    empty
                }
                .accessibilityElement(children: .combine)
            }
            GridRow {
                empty
                ForEach(columns.indices, id: \.self) { i in
                    cell("× " + lang.number(columns[i].input, 2), i, columns[i].ink, strong: true)
                        .overlay(alignment: .top) { rule(columns[i].ink) }
                        .overlay(alignment: .bottom) { rule(columns[i].ink) }
                }
                empty
            }
            ForEach(rows.indices, id: \.self) { row in
                GridRow {
                    title(row)
                    ForEach(columns.indices, id: \.self) { cell(lang.number(columns[$0].weights[row] * columns[$0].input, 2), $0, Theme.text, bottom: row == rows.count - 1) }
                    ZStack(alignment: .leading) {
                        Text(widest.1).hidden()
                        Text("= " + lang.number(columns.map { $0.weights[row] * $0.input }.reduce(0, +), 2)).foregroundStyle(Theme.text)
                    }
                    .fontWeight(.bold)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, design: .monospaced))
        .fixedSize()
    }

    private var empty: some View { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }

    private func title(_ row: Int) -> some View {
        Text(rows[row]).fontWeight(.bold).foregroundStyle(row < rowInks.count ? rowInks[row] : Theme.text)
    }

    private func rule(_ ink: Color) -> some View { Rectangle().fill(ink.opacity(0.45)).frame(height: 1) }

    private func cell(_ text: String, _ column: Int, _ ink: Color, strong: Bool = false, top: Bool = false, bottom: Bool = false) -> some View {
        ZStack {
            Text(widest.0).hidden()
            Text(text).fontWeight(strong ? .bold : .medium).foregroundStyle(ink)
        }
        .padding(.horizontal, 6)
        .frame(height: 30 * scale.figureScale)
        .background(columns[column].ink.opacity(lit == column ? 0.26 : 0.1), in: UnevenRoundedRectangle(
            topLeadingRadius: top ? Theme.rowRadius : 0, bottomLeadingRadius: bottom ? Theme.rowRadius : 0,
            bottomTrailingRadius: bottom ? Theme.rowRadius : 0, topTrailingRadius: top ? Theme.rowRadius : 0))
    }
}
