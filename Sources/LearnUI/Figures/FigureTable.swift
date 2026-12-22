import SwiftUI

/// Uma tabela de textos curtos numa figura. O texto aceita `código` e **negrito**.
package struct FigureTable: View {
    @Environment(\.textScale) private var scale
    let header: [String]
    let rows: [[String]]
    let mono: Set<Int>
    let trailing: Set<Int>
    let tints: [Int: Color]
    let selected: Int?

    /// - mono: colunas em fonte de código. - trailing: colunas de números. - tints: a cor do texto de
    /// uma coluna. - selected: a linha acesa.
    package init(header: [String], rows: [[String]], mono: Set<Int> = [], trailing: Set<Int> = [], tints: [Int: Color] = [:], selected: Int? = nil) {
        self.header = header
        self.rows = rows
        self.mono = mono
        self.trailing = trailing
        self.tints = tints
        self.selected = selected
    }

    package var body: some View {
        FlexTable(
            header: header.map { text in FlexCell(minWidth: minimum(text, mono: false)) { FigureTitle(text, color: Theme.secondary) } },
            rows: rows.map { row in row.enumerated().map { cell($1, column: $0) } },
            trailing: trailing,
            insets: EdgeInsets(top: 6, leading: 7, bottom: 6, trailing: 7)
        ) { row in
            if let selected { row == selected ? TokenPalette.identifier.opacity(0.16) : .clear } else { row.isMultiple(of: 2) ? Theme.fill : .clear }
        }
    }

    private func cell(_ text: String, column: Int) -> FlexCell {
        let color = tints[column] ?? Theme.text
        return FlexCell(minWidth: minimum(text, mono: mono.contains(column))) {
            if mono.contains(column) {
                Text(text)
                    .font(Theme.scaled(12, scale: scale, design: .monospaced))
                    .foregroundStyle(color)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                FigureNote(text, color: color)
            }
        }
    }

    private func minimum(_ text: String, mono: Bool) -> CGFloat {
        let size = 12.5 * min(scale, 1.6)
        return FlexColumns.longestWord(text, font: mono ? .monospacedSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size, weight: .bold)) + 2
    }
}
