import AppKit
import LearnCore
import LearnUI
import SwiftUI

/// O que o tema do Parsers tem de seu; o comum está no `Theme` do LearnUI.
extension Theme {
    /// O azul do calc.gram no topo da barra lateral e do ícone do app.
    static let brand = CourseID.parsers.color
    static let accent = Color.accentColor
    static let fillHover = selection
    /// Traço de diagramas: arestas de árvore, grades de tabela, contorno de ficha apagada.
    static let edge = Color.adaptive(dark: 0x445068, light: 0xA3ABBB, darkHC: 0x8590A8, lightHC: 0x5B6478)
    /// Linhas e setas das figuras do guia.
    static let figureLine = Color.adaptive(dark: 0xC3CAD8, light: 0x3C4350, darkHC: 0xFFFFFF, lightHC: 0x000000)
    /// Fundo opaco dos nós de árvore e das caixas de diagrama, por baixo do tom da categoria.
    static let node = Color.adaptive(dark: 0x141A26, light: 0xFFFFFF)
    /// Texto sobre um preenchimento na cor de `link`.
    static let onLink = Color.adaptive(dark: 0x0A0E16, light: 0xFFFFFF)
    /// Painel afundado dentro de um cartão: campo de entrada, bloco de código, subpainel.
    static let inset = Color(nsColor: .well(dark: 0.22, light: 0.04))
    /// O selo de lido e a barra de progresso: verde cheio com a marca branca por cima.
    static let readMark = Color.adaptive(dark: 0x2F9E4C, light: 0x248A3D)
    /// Fundo das linhas marcadas no editor: a do erro e a da chamada escolhida no rastro.
    static let failWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0xFF847D, alpha: 0.18), light: NSColor(hex: 0xC4302B, alpha: 0.12)))
    static let linkWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0x7DB2FF, alpha: 0.2), light: NSColor(hex: 0x0058C7, alpha: 0.12)))

    /// Blocos dentro do texto ou de um cartão: código, editor, avisos, subpainéis.
    static let insetRadius = innerRadius

    /// Corpo do texto corrido dos capítulos, em serifa.
    static let bodySize: CGFloat = 17
    /// Entrelinha extra e espaço entre parágrafos, em frações do corpo: a 17 pt dão linhas a
    /// cada 28 pt e parágrafos separados por pouco menos de uma linha.
    static let leading: CGFloat = 0.42
    static let paragraphGap: CGFloat = 1.1
    /// O texto dos guias: `<b>` em seminegrito e o marcador da lista na fonte herdada.
    static let richText = RichTextStyle(paragraphGap: paragraphGap, leading: leading, itemGap: leading, bold: .semibold, sizedBullet: false)
    /// Título das telas de trabalho (exercício, gramática, bancada).
    static let screenTitle = Font.system(size: 22, weight: .bold)
    static func screenTitle(_ scale: CGFloat) -> Font { scaled(22, scale: scale, maxFactor: 1.5, weight: .bold) }
    /// A margem de cada lado de uma página de leitura: menor quando falta largura para o conteúdo.
    static func pageMargin(_ scale: CGFloat, _ pane: Pane) -> CGFloat { scale >= 1.5 || pane.size.width < 640 ? 24 : 44 }
    /// Saída de código: testes, console, o rastro do Experimentar.
    static func mono(_ scale: CGFloat = 1) -> Font { .system(size: max(12 * scale, minimumSize), design: .monospaced) }
}

extension TokenPalette {
    /// Os não terminais das gramáticas, na cor dos tipos.
    static let nonterminal = type
}

extension View {
    /// Bloco afundado dentro de um cartão ou do texto.
    func inset(radius: CGFloat = Theme.insetRadius) -> some View {
        background(Theme.inset, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Aviso tingido (erro, dica, destaque): preenchimento leve na cor, no raio dos blocos.
    func tinted(_ color: Color, radius: CGFloat = Theme.insetRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(color.opacity(0.1), in: shape).overlay(shape.strokeBorder(color.opacity(0.35)))
    }
}

/// A linha pequena acima do título da página, na cor da seção.
struct Eyebrow: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color = Theme.link

    init(_ text: String, color: Color = Theme.link) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label(11, scale: scale))
            .tracking(Theme.sectionTracking)
            .foregroundStyle(color)
    }
}

/// Pílula de estado ("● PRONTO", "● RESOLVIDO"). Fica no conteúdo, então leva um preenchimento
/// tingido, e não vidro. O texto fica em `Theme.text` com o ponto colorido à esquerda para manter
/// contraste pleno (>= 4,5:1) sobre página, cartão e painel.
struct StatusPill: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color = Theme.secondary

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .textCase(.uppercase)
                .font(Theme.label(10, scale: min(scale, 1.3)))
                .tracking(Theme.columnTracking)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .frame(minHeight: 22)
        .background(color.opacity(0.12), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.28)))
        .accessibilityElement(children: .combine)
    }
}

/// Estado vazio no padrão do sistema: símbolo, título, uma frase curta.
struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 2)
                .accessibilityHidden(true)
            Text(title).font(Theme.cardTitle(scale)).foregroundStyle(Theme.text)
            Text(detail)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 320 * min(scale, 1.3))
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The "On this page" outline in the reading panel.
struct PageOutline: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let entries: [(title: String, anchor: String)]
    let go: (String) -> Void

    var body: some View {
        let current = ReadingPlace.current(of: entries.map(\.anchor)) ?? "top"
        VStack(alignment: .leading, spacing: 9 * min(scale, 1.4)) {
            LabelText(app.t("On this page", "Nesta página"))
            entry(title, anchor: "top", current: current == "top")
            ForEach(entries, id: \.anchor) { entry($0.title, anchor: $0.anchor, current: $0.anchor == current) }
        }
    }

    private func entry(_ text: String, anchor: String, current: Bool) -> some View {
        Button { go(anchor) } label: {
            Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .font(Theme.scaled(13, scale: scale, weight: current ? .semibold : .regular))
        .foregroundStyle(current ? Theme.text : Theme.prose)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

