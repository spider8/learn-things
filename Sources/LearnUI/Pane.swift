import SwiftUI

/// O espaço que a tela do meio tem agora, sem a barra lateral e o painel. Tabelas, figuras e
/// diagramas tiram daqui a largura e a altura que podem ocupar, em vez de um número fixo que
/// sobra numa janela pequena e falta numa grande.
public struct Pane: Equatable, Sendable {
    public var size: CGSize

    public init(size: CGSize) { self.size = size }

    /// Antes da primeira medida (e fora de uma tela que se mede), o detalhe da janela de 1440×900.
    public static let standard = Pane(size: CGSize(width: 840, height: 840))

    /// A largura para o conteúdo entre as margens, até `limit`.
    public func width(upTo limit: CGFloat, margins: CGFloat = 80) -> CGFloat {
        max(0, min(limit, size.width - margins))
    }

    /// Uma parte da altura visível, para o que rola por dentro ou é desenhado: cresce com a
    /// janela e nunca passa de `limit` nem desce de `minimum`.
    ///
    /// Só para telas que rolam. Numa tela fixa a altura da janela viraria a mínima do conteúdo, e
    /// a janela não encolheria mais: ali use `frame(maxHeight: .infinity)`.
    public func height(_ fraction: CGFloat, atLeast minimum: CGFloat, upTo limit: CGFloat = .infinity) -> CGFloat {
        min(max(size.height * fraction, minimum), max(limit, minimum))
    }
}

public extension EnvironmentValues {
    /// Posto por `measuresPane()` na coluna do meio de cada curso.
    @Entry var pane = Pane.standard
}

public extension View {
    /// A coluna do meio de um curso. Mede-se e entrega o tamanho às views de dentro em `\.pane`.
    ///
    /// A borda de cima da rolagem é a dura em todas as telas: na suave, que é a do sistema quando ninguém escolhe,
    /// um painel escuro passa por baixo da barra sem desfoque, e na aparência clara o nome da tela, preto, some nele.
    func measuresPane() -> some View { scrollEdgeEffectStyle(.hard, for: .top).modifier(PaneReader()) }

    /// Um bloco largo de uma página de leitura: fica em `minimum` enquanto cabe ali, cresce até a
    /// largura natural do conteúdo quando não cabe, e nunca passa da largura oferecida.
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

    // Sem isto, o SwiftUI posiciona tudo outra vez para procurar um alinhamento que ninguém usa.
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
