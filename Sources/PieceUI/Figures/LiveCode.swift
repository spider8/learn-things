import LearnUI
import SwiftUI

/// The call the figure is drawing, colored as in the editor and with the result in a comment. It
/// changes along with the drawing.
package struct LiveCode: View {
    @Environment(\.textScale) private var scale
    let lines: [String]
    /// The longest texts that can appear: the block starts at their size and doesn't wobble while
    /// the learner drags a control.
    let reserving: [[String]]

    package init(_ lines: [String], reserving: [[String]] = []) {
        self.lines = lines
        self.reserving = reserving
    }

    package var body: some View {
        let full = 12.5 * min(scale, 1.4)
        // In a narrow column the font shrinks before the line wraps.
        ViewThatFits(in: .horizontal) {
            block(full).fixedSize()
            block(max(full * 0.9, Theme.minimumSize)).fixedSize()
            block(max(full * 0.8, Theme.minimumSize)).fixedSize()
            block(max(full * 0.8, Theme.minimumSize))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func block(_ size: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(reserving, id: \.self) { text($0, size).hidden() }
            text(lines, size).textSelection(.enabled)
        }
    }

    private func text(_ lines: [String], _ size: CGFloat) -> some View {
        Text(CodePalette.attributed(lines.joined(separator: "\n"), size: size))
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
