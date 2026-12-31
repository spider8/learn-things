import SwiftUI

/// Measures the content by its natural width up to `limit`. The toolbar never shrinks an item:
/// without the ceiling, a long path pushes the buttons into the overflow menu (»). It also only
/// measures an item again with a different identity, so the user of this changes the `.id` together
/// with the limit.
public struct CappedWidth: Layout {
    private let limit: CGFloat

    public init(limit: CGFloat) {
        self.limit = limit
    }

    private func width(_ subviews: Subviews) -> CGFloat {
        min(subviews.first?.sizeThatFits(.unspecified).width ?? 0, limit)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(subviews)
        let height = subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: proposal.height)).height ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: width(subviews), height: bounds.height))
    }
}
