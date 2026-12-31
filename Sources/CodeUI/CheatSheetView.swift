import AppKit
import LearnCore
import LearnUI
import SwiftUI

/// The cheat sheet of a ```` ```cola ```` block: the commands in one column, as selectable code,
/// and what they do in the other.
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

    /// Each command is one text: two on the same line aren't copied together, and one doesn't split
    /// as long as it fits on the line below. No highlighting: they are fragments (`-k2,2`,
    /// `[a-z]`), and bash would read the option or regex at the start of the line as the name of a
    /// program.
    private func commands(_ commands: [String]) -> FlexCell {
        let font = NSFont.monospacedSystemFont(ofSize: codeSize, weight: .regular)
        return FlexCell(minWidth: commands.map { FlexColumns.longestWord($0, font: font) }.max() ?? 0) {
            // Whole: with a fraction, the sum of the widths rounds and the last piece jumps to the next line.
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
