import AppKit
import LearnCore
import LearnUI
import SwiftUI

/// A folha de cola de um bloco ```` ```cola ````: os comandos numa coluna, em código e
/// selecionáveis, e o que fazem na outra.
struct CheatSheetView: View {
    @Environment(\.searchHighlight) private var highlight
    let sheet: CheatSheet
    let size: CGFloat

    private var codeSize: CGFloat { max(size * 0.74, Theme.minimumSize) }
    private var textSize: CGFloat { max(size * 0.8, Theme.minimumSize) }

    var body: some View {
        FlexTable(
            header: [],
            rows: sheet.rows.map { row in
                [commands(row.commands), explanation(row.explanation ?? "")]
            },
            insets: EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        ) { $0.isMultiple(of: 2) ? Theme.fill : .clear }
        .clipShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    /// Cada comando é um texto: dois da mesma linha não se copiam juntos, e um não se parte enquanto
    /// cabe na linha de baixo. Sem realce: são pedaços (`-k2,2`, `[a-z]`), e o bash leria a opção
    /// ou a regex do começo da linha como o nome de um programa.
    private func commands(_ commands: [String]) -> FlexCell {
        let font = NSFont.monospacedSystemFont(ofSize: codeSize, weight: .regular)
        return FlexCell(minWidth: commands.map { FlexColumns.longestWord($0, font: font) }.max() ?? 0) {
            // Inteiro: com fração, a soma das larguras arredonda e a última peça pula de linha.
            FlowLayout(spacing: codeSize.rounded()) {
                ForEach(Array(commands.enumerated()), id: \.offset) { _, command in
                    Text(AttributedString(command).highlighting(highlight))
                        .font(.system(size: codeSize, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func explanation(_ text: String) -> FlexCell {
        FlexCell(minWidth: FlexColumns.longestWord(text, font: .systemFont(ofSize: textSize))) {
            Text(AttributedString(text).highlighting(highlight))
                .font(.system(size: textSize))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
