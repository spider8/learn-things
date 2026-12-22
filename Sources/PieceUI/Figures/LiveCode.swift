import LearnUI
import SwiftUI

/// A chamada que a figura está desenhando, colorida como no editor e com o resultado num comentário.
/// Muda junto com o desenho.
package struct LiveCode: View {
    @Environment(\.textScale) private var scale
    let lines: [String]
    /// Os textos mais longos que podem aparecer: o bloco já nasce do tamanho deles e não balança
    /// enquanto o aluno arrasta um controle.
    let reserving: [[String]]

    package init(_ lines: [String], reserving: [[String]] = []) {
        self.lines = lines
        self.reserving = reserving
    }

    package var body: some View {
        let full = 12.5 * min(scale, 1.4)
        // Numa coluna estreita a letra encolhe antes de a linha quebrar.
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
