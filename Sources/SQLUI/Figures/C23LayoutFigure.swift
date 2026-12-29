import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A mesma tabela cortada em páginas de linhas e em blocos de colunas, e o que cada operação toca nas duas.
struct LayoutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var task = RowColumnPages.Task.sum
    @State private var columns: Set<RowColumnPages.Column> = [.valor]

    private var k: CGFloat { scale.figureScale }
    private var layout: RowColumnPages { RowColumnPages(task: task, columns: columns) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Operação"), selection: $task, options: [
                (.sum, lang.t("scan the table", "varrer a tabela")), (.readRow, lang.t("read row 5", "ler a linha 5")), (.writeRow, lang.t("write row 9", "gravar a linha 9")),
            ])
            FlowLayout(spacing: 6) {
                ForEach(RowColumnPages.Column.allCases, id: \.self) { column in
                    FlagChip(name: column.name, isOn: Binding {
                        task != .sum || columns.contains(column)
                    } set: { on in
                        if on { columns.insert(column) } else { columns.remove(column) }
                    })
                }
            }
            .disabled(task != .sum)
            .opacity(task == .sum ? 1 : 0.5)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 28) { panels }
                VStack(spacing: 18) { panels }
            }
            legend
            FigureNote(note, reserving: [Self.scanning(lang), Self.reading(lang), Self.writing(lang)], lines: .center)
                .frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: layout)
    }

    // MARK: As duas metades

    @ViewBuilder private var panels: some View {
        panel(lang.t("by row", "por linha"), byColumn: false)
        panel(lang.t("by column", "por coluna"), byColumn: true)
    }

    private func panel(_ title: String, byColumn: Bool) -> some View {
        VStack(spacing: 8) {
            FigureTitle(title)
            VStack(spacing: 4) {
                HStack(spacing: byColumn ? 3 : 0) {
                    ForEach(RowColumnPages.Column.allCases, id: \.self) { column in
                        Text(verbatim: column.name)
                            .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold, design: .monospaced))
                            .foregroundStyle(layout.touches(column: column) ? TokenPalette.identifier : Theme.secondary)
                            .lineLimit(1)
                            .frame(width: width(column))
                    }
                }
                if byColumn {
                    HStack(spacing: 3) {
                        ForEach(RowColumnPages.Column.allCases, id: \.self) { column in
                            block(touched: layout.touches(column: column)) {
                                VStack(spacing: 2) { ForEach(1...2 * RowColumnPages.rowsPerPage, id: \.self) { cell($0, column, byColumn: true) } }
                            }
                        }
                    }
                } else {
                    VStack(spacing: 6) {
                        ForEach(0..<2, id: \.self) { page in
                            block(touched: layout.touches(page: page)) {
                                VStack(spacing: 2) {
                                    ForEach(1...RowColumnPages.rowsPerPage, id: \.self) { i in
                                        HStack(spacing: 0) {
                                            ForEach(RowColumnPages.Column.allCases, id: \.self) { cell(page * RowColumnPages.rowsPerPage + i, $0, byColumn: false) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            score(byColumn: byColumn)
        }
        .accessibilityElement(children: .combine)
    }

    private func width(_ column: RowColumnPages.Column) -> CGFloat { [24, 28, 52, 66, 50][column.rawValue] * k }

    /// O que o disco entrega de uma vez: uma página ou um bloco de coluna.
    private func block(touched: Bool, @ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return content()
            .padding(.horizontal, 1).padding(.vertical, 3)
            .background(TokenPalette.identifier.opacity(touched ? 0.08 : 0), in: shape)
            .overlay(shape.strokeBorder(touched ? TokenPalette.identifier : Theme.hairline, lineWidth: touched ? 1.5 : 1))
    }

    @ViewBuilder private func cell(_ row: Int, _ column: RowColumnPages.Column, byColumn: Bool) -> some View {
        let state = row > RowColumnPages.rows.count ? .free : layout.state(.init(row: row, column: column), byColumn: byColumn)
        let text = state == .free ? "·" : RowColumnPages.rows[row - 1][column.rawValue]
        Text(verbatim: column == .valor && lang == .pt ? text.replacingOccurrences(of: ".", with: ",") : text)
            .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: state == .used ? .bold : .regular, design: .monospaced))
            .foregroundStyle(state == .used ? Theme.text : state == .wasted ? Theme.warn : Theme.tertiary)
            .lineLimit(1)
            .frame(width: width(column) - (byColumn ? 2 : 0), height: 17 * k)
            .background(state == .used ? TokenPalette.identifier.opacity(0.42) : state == .wasted ? Theme.warn.opacity(0.1) : .clear)
    }

    private func score(byColumn: Bool) -> some View {
        let touched = byColumn ? RowColumnPages.Column.allCases.count { layout.touches(column: $0) } : (0..<2).count { layout.touches(page: $0) }
        let unit = byColumn ? lang.t("\(touched) of 5 blocks", "\(touched) de 5 blocos") : lang.t("\(touched) of 2 pages", "\(touched) de 2 páginas")
        return VStack(spacing: 2) {
            Text(verbatim: unit).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            Text(verbatim: layout.pages(byColumn: byColumn).map { lang.t("measured in the 60,000 rows: \($0) pages", "medido nas 60 mil linhas: \($0) páginas") } ?? " ")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .monospacedDigit()
        .contentTransition(.numericText())
    }

    private var legend: some View {
        FlowLayout(spacing: 14) {
            mark(TokenPalette.identifier.opacity(0.42), task == .writeRow ? lang.t("written", "gravado") : lang.t("used", "usado"))
            mark(Theme.warn.opacity(0.3), lang.t("came along", "veio junto"))
            mark(.clear, lang.t("not touched", "não tocado"))
        }
    }

    private func mark(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.hairline)).frame(width: 14 * k, height: 11 * k)
            Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: As notas

    private var note: String {
        switch task {
        case .readRow: Self.reading(lang)
        case .writeRow: Self.writing(lang)
        case .sum where columns.isEmpty:
            lang.t("A `count(*)` needs no column at all. The row store still goes through every page; a column store has the count of each block written in its header.",
                   "Um `count(*)` não precisa de coluna nenhuma. Por linha, passa-se por todas as páginas mesmo assim; por coluna, a contagem de cada bloco já está escrita no cabeçalho dele.")
        case .sum where columns.count == 5:
            lang.t("With all the columns nothing is read for nothing. Even so storing by column reads a third: each block is compressed, and there isn't a header per row.",
                   "Com todas as colunas nada é lido à toa. Mesmo assim, por coluna lê-se um terço: cada bloco é comprimido, e não há um cabeçalho por linha.")
        case .sum: Self.scanning(lang)
        }
    }

    private static func scanning(_ lang: AppLanguage) -> String {
        lang.t("By row, the page is the smallest thing that can be read, and it brings the columns nobody asked for. By column, only the marked blocks leave the disk.",
               "Por linha, a página é o mínimo que se lê, e ela traz as colunas que ninguém pediu. Por coluna, só os blocos marcados saem do disco.")
    }
    private static func reading(_ lang: AppLanguage) -> String {
        lang.t("By row, row 5 is whole on one page. By column its five values live in five blocks, and each one is read and decompressed **whole** to hand over a single value.",
               "Por linha, a linha 5 está inteira numa página. Por coluna, os cinco valores dela moram em cinco blocos, e cada um é lido e descomprimido **inteiro** para entregar um valor só.")
    }
    private static func writing(_ lang: AppLanguage) -> String {
        lang.t("By row, the new row goes into the free space of one page. By column it becomes five pieces in five compressed blocks. That's why column stores gather writes and store them in batches.",
               "Por linha, a linha nova entra no espaço livre de uma página. Por coluna, ela vira cinco pedaços em cinco blocos comprimidos. Por isso os bancos colunares juntam as escritas e gravam em lotes.")
    }
}
