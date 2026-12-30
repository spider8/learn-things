import SwiftUI

/// Uma fileira que quebra linha quando acaba a largura. Ocupa só a largura da linha mais comprida, e
/// quem a contém decide se ela fica no começo ou no centro.
public struct FlowLayout: Layout {
    public var spacing: CGFloat
    public var centered: Bool

    public init(spacing: CGFloat = 6, centered: Bool = false) {
        self.spacing = spacing
        self.centered = centered
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let widest = rows.map { $0.width }.max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: widest, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX + (centered ? max(bounds.width - row.width, 0) / 2 : 0)
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// As linhas da figura. Uma peça mais larga que a linha inteira ganha a largura da linha, e o
    /// texto dela corta em vez de passar da borda.
    private func arrange(_ subviews: Subviews, width: CGFloat) -> [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] = []
        var items: [(Int, CGSize)] = [], x: CGFloat = 0, height: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            // A folga cobre o arredondamento: a largura que a própria fileira pediu volta como largura dada, e
            // sem ela a última peça às vezes desce para uma linha sem altura reservada.
            if !items.isEmpty, x + size.width > width + 0.5 {
                rows.append((items, x - spacing, height))
                items = []
                x = 0
                height = 0
            }
            items.append((index, size))
            x += size.width + spacing
            height = max(height, size.height)
        }
        if !items.isEmpty { rows.append((items, x - spacing, height)) }
        return rows
    }
}
