import SwiftUI

/// Cards in equal columns, as many as fit with `minimum` each, and those in a row with the height
/// of the tallest. Unlike `LazyVGrid`, whoever uses it can ask for the column width.
public struct CardGrid: Layout {
    let minimum: CGFloat
    let limit: Int
    let spacing: CGFloat

    public init(minimum: CGFloat, limit: Int = .max, spacing: CGFloat = 12) {
        self.minimum = minimum
        self.limit = limit
        self.spacing = spacing
    }

    public func columnWidth(in width: CGFloat) -> CGFloat {
        let count = CGFloat(columns(in: width))
        return (width - spacing * (count - 1)) / count
    }

    private func columns(in width: CGFloat) -> Int {
        min(max(Int((width + spacing) / (minimum + spacing)), 1), limit)
    }

    /// The rows, with each one's height. A `wholeRow` card closes the open row and takes its own.
    private func rows(_ subviews: Subviews, width: CGFloat) -> [(cards: [LayoutSubview], width: CGFloat, height: CGFloat)] {
        let count = columns(in: width), column = columnWidth(in: width)
        var groups: [(cards: [LayoutSubview], width: CGFloat)] = []
        for view in subviews {
            if view[WholeRow.self] {
                groups.append(([view], width))
            } else if let last = groups.last, last.cards.count < count, !last.cards[0][WholeRow.self] {
                groups[groups.count - 1].cards.append(view)
            } else {
                groups.append(([view], column))
            }
        }
        return groups.map { group in
            (group.cards, group.width, group.cards.map { $0.sizeThatFits(.init(width: group.width, height: nil)).height }.max() ?? 0)
        }
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minimum
        let rows = rows(subviews, width: width.isFinite ? width : minimum)
        return CGSize(width: width, height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            for (i, view) in row.cards.enumerated() {
                view.place(at: CGPoint(x: bounds.minX + CGFloat(i) * (row.width + spacing), y: y),
                           proposal: .init(width: row.width, height: row.height))
            }
            y += row.height + spacing
        }
    }

    fileprivate struct WholeRow: LayoutValueKey {
        static let defaultValue = false
    }
}

extension View {
    /// In a `CardGrid`, the card takes the whole row.
    public func wholeCardRow() -> some View { layoutValue(key: CardGrid.WholeRow.self, value: true) }
}
