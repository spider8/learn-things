import SwiftUI

/// Mede o conteúdo pela largura natural até `limit`. A barra de ferramentas nunca encolhe um item:
/// sem o teto, um caminho comprido empurra os botões para o menu de sobra (»). Ela também só mede
/// de novo um item com outra identidade, então quem usa troca o `.id` junto com o limite.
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
