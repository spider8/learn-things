import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O mesmo corte nas três numerações: quem entra em "os N primeiros".
struct RankingTiesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var cut = 5.0

    var body: some View {
        let n = Int(cut), kinds = RankSketch.Kind.allCases, s = scale.figureScale
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureTitle("WHERE … <= \(n)", color: RowInk.key, mono: true).fixedSize()
                Slider(value: $cut, in: 1...8, step: 1) { Text(lang.t("Cutoff", "Corte")) }
                    .labelsHidden()
                    .figureControls()
                    .frame(maxWidth: 260)
                    .accessibilityValue("\(n)")
            }
            Grid(horizontalSpacing: 6, verticalSpacing: 4) {
                GridRow {
                    FigureNote(lang.t("player", "jogador")).gridColumnAlignment(.leading)
                    FigureNote(lang.t("points", "pontos"))
                    ForEach(kinds, id: \.self) { FigureTitle($0.rawValue.replacingOccurrences(of: "_", with: "_\u{200B}"), color: RowInk.work, mono: true).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8) }
                }
                ForEach(RankSketch.board.indices, id: \.self) { i in
                    let row = RankSketch.board[i], tied = RankSketch.board.filter { $0.points == row.points }.count > 1
                    GridRow {
                        Text(row.name).font(Theme.scaled(13, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.text)
                        Text("\(row.points)").font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: tied ? .bold : .regular, design: .monospaced)).foregroundStyle(tied ? RowInk.key : Theme.text)
                        ForEach(kinds, id: \.self) { kind in cell(kind, i, n) }
                    }
                    .padding(.top, i > 0 && RankSketch.board[i - 1].points != row.points ? 5 : 0)
                }
                GridRow {
                    FigureNote(lang.t("rows that pass", "linhas que passam")).gridCellColumns(2).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(kinds, id: \.self) { kind in
                        Text("\(RankSketch.passing(kind, n))")
                            .font(Theme.scaled(19, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                            .foregroundStyle(RowInk.kept)
                            .contentTransition(.numericText())
                    }
                }
                .padding(.top, 8)
            }
            .frame(maxWidth: 480 * s)
            FigureNote(note(n), reserving: (1...8).map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.25), value: n)
    }

    private func cell(_ kind: RankSketch.Kind, _ i: Int, _ n: Int) -> some View {
        let value = RankSketch.value(kind, i), passes = value <= n
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text("\(value)")
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: passes ? .bold : .regular, design: .monospaced))
            .foregroundStyle(passes ? Theme.text : Theme.secondary)
            .frame(maxWidth: .infinity, minHeight: 24 * scale.figureScale)
            .background(passes ? RowInk.kept.opacity(0.2) : Theme.fill.opacity(0.5), in: shape)
            .overlay(shape.strokeBorder(passes ? RowInk.kept.opacity(0.6) : Theme.hairline))
            .accessibilityValue(passes ? lang.t("passes", "passa") : lang.t("stays out", "fica de fora"))
    }

    /// Quantos do último grupo de empate o `row_number` deixou de fora.
    private func note(_ n: Int) -> String {
        let last = RankSketch.board[n - 1].points
        let left = RankSketch.board.indices.filter { $0 >= n && RankSketch.board[$0].points == last }.count
        let split = left > 0
            ? lang.t("`row_number` cuts through a tie: **\(left)** with \(last) points \(left == 1 ? "stays" : "stay") out, with no criterion. ", "O `row_number` corta no meio de um empate: **\(left)** com \(last) pontos \(left == 1 ? "fica" : "ficam") de fora, sem critério. ")
            : lang.t("Here `row_number` doesn't cut through a tie. ", "Aqui o `row_number` não corta nenhum empate. ")
        if n == 1 { return split + lang.t("With a cutoff of 1, the three only differ when first place is tied.", "Com o corte em 1, os três só diferem quando há empate no primeiro lugar.") }
        return split + lang.t("`rank` lets in whoever has fewer than \(n) people ahead; `dense_rank`, whoever has one of the \(n) highest scores.", "O `rank` deixa entrar quem tem menos de \(n) na frente; o `dense_rank`, quem tem uma das \(n) maiores pontuações.")
    }
}

/// As seis linhas se espremem no resumo, ou o resumo vai para o lado de cada uma.
struct WindowVersusGroupFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = OverSketch.Mode.partition

    var body: some View {
        let sketch = OverSketch(mode)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Query", "Consulta"), selection: $mode, options: [(.group, "GROUP BY"), (.partition, "PARTITION BY"), (.ordered, "PARTITION BY … ORDER BY")])
            LiveSQL(sketch.sql, reserving: OverSketch.Mode.allCases.map { OverSketch($0).sql })
            rows(sketch)
            FigureNote(note(mode), reserving: OverSketch.Mode.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.45), value: mode)
    }

    private func rows(_ sketch: OverSketch) -> some View {
        let s = scale.figureScale, tall = 32 * s, group = mode == .group
        return GeometryReader { box in
            let right = 112 * s, left = box.size.width - right - 26 * s
            let place = { (i: Int) in (CGFloat(i) + 0.5) * tall + (i > 2 ? 14 * s : 0) }
            ZStack {
                ForEach(OverSketch.rows.indices, id: \.self) { i in
                    let row = OverSketch.rows[i], middle = i < 3 ? 1 : 4, y = place(group ? middle : i), first = i == middle
                    tile(RowInk.left) {
                        Text(group ? lang.t("category \(row.category)", "categoria \(row.category)") : row.name).lineLimit(1).minimumScaleFactor(0.85)
                        Spacer(minLength: 4)
                        if !group { Text(lang.cents(Double(row.cents))).fontDesign(.monospaced).fixedSize() }
                    }
                    .frame(width: left, height: tall - 5)
                    .position(x: left / 2, y: y)
                    .opacity(group && !first ? 0 : 1)
                    .accessibilityHidden(group && !first)
                    Image(systemName: "arrow.right").font(.system(size: 11 * s)).foregroundStyle(Theme.secondary).position(x: left + 13 * s, y: y).opacity(group && !first ? 0 : 1).accessibilityHidden(true)
                    tile(RowInk.work) {
                        Spacer(minLength: 0)
                        Text(lang.cents(Double(sketch.average(i)))).fontDesign(.monospaced).fontWeight(.bold).contentTransition(.numericText()).fixedSize()
                    }
                    .frame(width: right, height: tall - 5)
                    .position(x: box.size.width - right / 2, y: y)
                    .opacity(group && !first ? 0 : 1)
                    .accessibilityHidden(group && !first)
                }
            }
        }
        .frame(height: 6 * tall + 14 * s)
        .frame(maxWidth: 460 * s)
    }

    private func tile(_ tint: Color, @ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(spacing: 6) { content() }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(0.12), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.4)))
            .accessibilityElement(children: .combine)
    }

    private func note(_ mode: OverSketch.Mode) -> String {
        switch mode {
        case .group: lang.t("Six rows became **two**. The name and the price of each product are gone.", "Seis linhas viraram **duas**. O nome e o preço de cada produto se perderam.")
        case .partition: lang.t("The six rows are still there, each with the average of **its category** next to it.", "As seis linhas continuam, cada uma com a média da **sua categoria** ao lado.")
        case .ordered: lang.t("With `ORDER BY`, the average only goes **from the start of the partition to the current row**. The last row of each category has the full average.", "Com `ORDER BY`, a média só vai **do começo da partição até a linha atual**. A última linha de cada categoria tem a média completa.")
        }
    }
}
