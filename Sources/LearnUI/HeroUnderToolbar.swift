import SwiftUI

public extension View {
    /// Numa rolagem que começa com uma imagem de abertura: a imagem vai até a borda da janela, sem
    /// faixa por cima, e a barra ganha fundo e linha quando o texto rola para baixo dela. O efeito de
    /// borda do sistema não serve: ele também cobriria a imagem, e some com o fundo da barra.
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
                // Sem altura: só o fundo dela sobe pela margem segura, que é a altura da barra.
                Divider()
                    .background(.bar, ignoresSafeAreaEdges: .top)
                    .opacity(scrolled ? 1 : 0)
                    .motionSafeAnimation(.easeOut(duration: 0.15), value: scrolled)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
