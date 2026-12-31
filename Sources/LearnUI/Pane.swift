import SwiftUI

/// The space the middle screen has now, without the sidebar and the panel. Tables, figures and
/// diagrams take from here the width and height they may occupy, instead of a fixed number that is
/// too much in a small window and too little in a large one.
public struct Pane: Equatable, Sendable {
    public var size: CGSize

    public init(size: CGSize) { self.size = size }

    /// Before the first measurement (and outside a screen that measures itself), the detail of the
    /// 1440×900 window.
    public static let standard = Pane(size: CGSize(width: 840, height: 840))

    /// The width for content between the margins, up to `limit`.
    public func width(upTo limit: CGFloat, margins: CGFloat = 80) -> CGFloat {
        max(0, min(limit, size.width - margins))
    }

    /// A fraction of the visible height, for what scrolls internally or is drawn: grows with the
    /// window and never goes above `limit` or below `minimum`.
    ///
    /// Only for screens that scroll. On a fixed screen the window's height would become the
    /// content's minimum, and the window couldn't shrink anymore: use `frame(maxHeight: .infinity)`
    /// there.
    public func height(_ fraction: CGFloat, atLeast minimum: CGFloat, upTo limit: CGFloat = .infinity) -> CGFloat {
        min(max(size.height * fraction, minimum), max(limit, minimum))
    }
}

public extension EnvironmentValues {
    /// Set by `measuresPane()` on each course's middle column.
    @Entry var pane = Pane.standard
}

public extension View {
    /// A course's middle column. Measures itself and hands the size to the views inside through `\.pane`.
    ///
    /// The top scroll edge is the hard one on every screen: with the soft one, the system's when
    /// nobody chooses, a dark panel passes under the toolbar without blur, and in light appearance
    /// the screen's name, in black, disappears into it.
    func measuresPane() -> some View { scrollEdgeEffectStyle(.hard, for: .top).modifier(PaneReader()) }

    /// A wide block on a reading page: stays at `minimum` while it fits there, grows to the
    /// content's natural width when it doesn't, and never exceeds the offered width.
    func wideBlock(minimum: CGFloat) -> some View {
        WideBlock(minimum: minimum) { self }
    }
}

private struct PaneReader: ViewModifier {
    @State private var pane = Pane.standard

    func body(content: Content) -> some View {
        content
            .environment(\.pane, pane)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                if size.width > 0, size.height > 0 { pane = Pane(size: size) }
            }
    }
}

private struct WideBlock: Layout {
    let minimum: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        return content.sizeThatFits(.init(width: width(for: content, offered: proposal.width), height: nil))
    }

    // Without this, SwiftUI lays everything out again to look for an alignment nobody uses.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(width: bounds.width, height: bounds.height))
    }

    private func width(for content: LayoutSubview, offered: CGFloat?) -> CGFloat {
        let natural = max(content.sizeThatFits(.unspecified).width, minimum)
        return min(natural, offered ?? natural)
    }
}
