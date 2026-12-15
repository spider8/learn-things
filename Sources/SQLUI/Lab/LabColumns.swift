import SwiftUI

/// Os cartões de um laboratório: uma pilha enquanto a tela é estreita e, a partir de `splitsAt`,
/// duas colunas. Os marcados com `inTrailingColumn()` vão para a da direita. É um `Layout`, e não
/// um `if` com duas pilhas, para o editor não perder o foco e o desfazer quando a janela muda.
struct LabColumns: Layout {
    /// A parte da largura que fica com a coluna da esquerda.
    var leading: CGFloat = 0.5
    let splitsAt: CGFloat
    var spacing: CGFloat = 18

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let split = width >= splitsAt
        let left = split ? ((width - spacing) * leading).rounded() : width
        var bottoms: (left: CGFloat, right: CGFloat) = (0, 0)
        return subviews.map { view in
            let trailing = split && view[TrailingColumn.self]
            let w = trailing ? width - spacing - left : left
            let y = trailing ? bottoms.right : bottoms.left
            let size = CGSize(width: w, height: view.sizeThatFits(.init(width: w, height: nil)).height)
            if trailing { bottoms.right = y + size.height + spacing } else { bottoms.left = y + size.height + spacing }
            return CGRect(origin: CGPoint(x: trailing ? left + spacing : 0, y: y), size: size)
        }
    }
}

private struct TrailingColumn: LayoutValueKey {
    static let defaultValue = false
}

extension View {
    func inTrailingColumn() -> some View { layoutValue(key: TrailingColumn.self, value: true) }
}
