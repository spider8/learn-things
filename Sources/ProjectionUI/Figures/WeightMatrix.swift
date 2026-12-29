import LearnCore
import LearnUI
import SwiftUI

/// Uma tabela de pesos com a conta aberta: cada coluna é uma seta, vezes a coordenada dela, e a soma sai à direita.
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
    /// O nome de cada linha, que se repete na das somas.
    let rows: [String]
    /// A cor do nome de cada linha, quando as linhas são setas.
    var rowInks: [Color] = []
    /// A coluna em que o aluno acabou de mexer.
    var lit: Int?
    /// O maior texto de uma célula e o de uma soma: a tabela nasce com a largura deles.
    var widest = ("−51,96", "= −103,92")
    var write: ((Double) -> String)?

    var body: some View {
        // Numa coluna estreita a letra encolhe antes de a tabela passar da borda.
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
