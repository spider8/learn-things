import SwiftUI

public extension View {
    /// In a scroll view that starts with a hero image: the image goes up to the window edge, with
    /// no band over it, and the toolbar gets a background and a line when text scrolls under it.
    /// The system's edge effect doesn't work: it would also cover the image, and it goes away with
    /// the toolbar background.
    func heroUnderToolbar() -> some View { modifier(HeroUnderToolbar()) }
}

private struct HeroUnderToolbar: ViewModifier {
    @State private var scrolled = false

    func body(content: Content) -> some View {
        content
            .scrollEdgeEffectHidden(true, for: .top)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 12 } action: { scrolled = $1 }
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) {
                // No height: only its background goes up through the safe area, which is the height
                // of the toolbar.
                Divider()
                    .background(.bar, ignoresSafeAreaEdges: .top)
                    .opacity(scrolled ? 1 : 0)
                    .motionSafeAnimation(.easeOut(duration: 0.15), value: scrolled)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
