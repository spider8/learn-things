import SwiftUI

/// Cartões em colunas iguais, tantas quantas cabem com `minimum` cada uma, e os de uma linha com
/// a altura do maior. Ao contrário do `LazyVGrid`, quem a usa pode perguntar a largura da coluna.
struct CardGrid: Layout {
    let minimum: CGFloat
    var spacing: CGFloat = 12

    func columnWidth(in width: CGFloat) -> CGFloat {
        let count = CGFloat(columns(in: width))
        return (width - spacing * (count - 1)) / count
    }

    private func columns(in width: CGFloat) -> Int {
        max(Int((width + spacing) / (minimum + spacing)), 1)
    }

    private func rowHeights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let count = columns(in: width), column = columnWidth(in: width)
        return stride(from: 0, to: subviews.count, by: count).map { start in
            subviews[start..<min(start + count, subviews.count)]
                .map { $0.sizeThatFits(.init(width: column, height: nil)).height }.max() ?? 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minimum
        let rows = rowHeights(subviews, width: width.isFinite ? width : minimum)
        return CGSize(width: width, height: rows.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let count = columns(in: bounds.width), column = columnWidth(in: bounds.width)
        var y = bounds.minY
        for (row, height) in rowHeights(subviews, width: bounds.width).enumerated() {
            for (i, view) in subviews[(row * count)..<min((row + 1) * count, subviews.count)].enumerated() {
                view.place(at: CGPoint(x: bounds.minX + CGFloat(i) * (column + spacing), y: y),
                           proposal: .init(width: column, height: height))
            }
            y += height + spacing
        }
    }
}
