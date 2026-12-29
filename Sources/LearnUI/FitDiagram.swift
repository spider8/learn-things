import SwiftUI

/// Quanto ampliar um desenho de tamanho fixo (figura, árvore, trilhos) para a largura e a altura
/// que há. Ampliar aproveita a janela grande; reduzir para num piso em que o texto ainda se lê, e
/// só daí em diante o desenho rola.
public enum DiagramFit {
    /// - readable: a menor escala em que o menor texto do desenho tem 10 pt.
    public static func zoom(
        natural: CGSize, in space: CGSize, readable: CGFloat = 0.85, upTo limit: CGFloat = 1.6
    ) -> CGFloat {
        guard natural.width > 0, natural.height > 0, space.width > 0 else { return 1 }
        let byHeight = space.height > 0 ? space.height / natural.height : .infinity
        // A altura freia a ampliação, mas não encolhe abaixo do tamanho natural: a página rola.
        let fit = min(space.width / natural.width, max(byHeight, 1))
        // Por menos de 5% o desenho cede: rolar para mostrar três pontos de margem parecia esconder algo.
        if fit < readable, fit >= readable * 0.95 { return fit }
        return min(max(fit, readable), max(limit, readable))
    }
}

/// O corpo do código numa caixa mais estreita que a linha mais longa: encolhe até caber, e só abaixo
/// do piso o código rola. Um diagrama de caracteres cortado no meio não se lê.
public enum CodeFit {
    /// - textWidth: a largura do código no corpo `full`. - available: a da caixa, sem as margens;
    /// zero enquanto não foi medida.
    public static func fontSize(full: CGFloat, textWidth: CGFloat, available: CGFloat) -> CGFloat {
        guard textWidth > available, available > 0 else { return full }
        // Em quartos de ponto, para baixo: a largura do texto não é exatamente proporcional ao corpo.
        let fitted = (full * available / textWidth * 4).rounded(.down) / 4
        return min(max(fitted, Theme.minimumSize, full * 0.77), full)
    }
}

/// Um desenho que se redesenha na escala pedida, com rolagem lateral só abaixo do piso de leitura.
/// `content` recebe a escala e multiplica por ela medidas e fontes, para o texto sair nítido; um
/// `scaleEffect` borraria.
public struct FitDiagram<Content: View>: View {
    private let natural: CGSize
    private let maxHeight: CGFloat
    private let readable: CGFloat
    private let limit: CGFloat
    private let content: (CGFloat) -> Content
    @State private var width: CGFloat = 0

    public init(
        natural: CGSize, maxHeight: CGFloat = 0, readable: CGFloat = 0.85, upTo limit: CGFloat = 1.6,
        @ViewBuilder content: @escaping (CGFloat) -> Content
    ) {
        self.natural = natural
        self.maxHeight = maxHeight
        self.readable = readable
        self.limit = limit
        self.content = content
    }

    public var body: some View {
        let zoom = DiagramFit.zoom(natural: natural, in: CGSize(width: width, height: maxHeight), readable: readable, upTo: limit)
        let drawn = CGSize(width: natural.width * zoom, height: natural.height * zoom)
        VStack(spacing: 0) {
            // A largura ideal é a natural: é ela que um `wideBlock` usa para crescer.
            Color.clear.frame(idealWidth: natural.width, maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0, drawn.width > width + 1 {
                ScrollView(.horizontal) { content(zoom).frame(width: drawn.width, height: drawn.height) }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .horizontalScrollCue()
            } else if width > 0 {
                // Sem o mínimo zero, o desenho da largura anterior segura a coluna aberta quando a
                // janela encolhe, e a medida nunca desce.
                content(zoom).frame(width: drawn.width, height: drawn.height)
                    .frame(minWidth: 0, idealWidth: natural.width, maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
