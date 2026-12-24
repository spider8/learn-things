import LearnCore
import LearnUI
import SwiftUI

/// O que o tema dos cursos de peças tem de seu; o comum está no `Theme` do LearnUI.
extension Theme {
    /// Tinta dos botões principais: a cor de destaque escolhida nos Ajustes do Sistema.
    package static let accent = Color.accentColor
    package static func screenTitle(_ scale: CGFloat) -> Font {
        Theme.scaled(22, scale: scale, maxFactor: 1.45, weight: .bold)
    }
}

/// Pílula de estado ("Resolvido", "3 de 13 testes"). Fica no conteúdo, então leva um
/// preenchimento tingido, e não vidro: o vidro é da camada dos controles.
package struct Pill: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color = Theme.secondary
    var symbol: String?

    package init(text: String, color: Color = Theme.secondary, symbol: String? = nil) {
        self.text = text
        self.color = color
        self.symbol = symbol
    }

    package var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .bold))
            }
            Text(text)
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 20)
        .background(color.opacity(0.12), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.75))
    }
}

/// Tela ou painel sem conteúdo ainda: símbolo, uma linha de título e até três de explicação.
package struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let text: String

    package init(symbol: String, title: String, text: String) {
        self.symbol = symbol
        self.title = title
        self.text = text
    }

    package var body: some View {
        // Num painel baixo ou estreito a explicação não cabe: rola, em vez de sair com reticências.
        ViewThatFits(in: .vertical) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { content.frame(maxWidth: .infinity) }.verticalScrollFade()
        }
        .accessibilityElement(children: .combine)
    }

    private var content: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
            Text(text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 320)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
    }
}

/// O Markdown dos cursos de peças: o código sai colorido na linguagem do bloco, no centro de uma
/// caixa com rolagem horizontal clara, e um bloco `figure` sai como o desenho do curso.
extension MarkdownText {
    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { info, body, size in
            FencedBlock(info: info, text: body, size: size)
        }
    }
}

/// Código só de leitura, colorido e no centro da caixa, com as linhas alinhadas entre si.
package struct CodeBox: View {
    let code: String
    /// O que segue as crases: `ts`, `sql`, `html`, `text`.
    let language: String
    /// O corpo do texto em volta, já na escala.
    let size: CGFloat
    var padding: CGFloat = 12

    package init(code: String, language: String, size: CGFloat, padding: CGFloat = 12) {
        self.code = code
        self.language = language
        self.size = size
        self.padding = padding
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        CodeScroll(code, size: max(size * 0.76, Theme.minimumSize + 1), padding: padding, centered: true) {
            CodePalette.attributed(code, language: language, size: $0)
        }
        .background(Theme.fill, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// As regras de ouro de uma peça, numeradas.
package struct RulesBox: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let rules: [String]

    package init(rules: [String]) {
        self.rules = rules
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(rules.count == 4 ? lang.t("The four rules", "As quatro regras") : lang.t("The rules", "As regras"))
            ForEach(Array(rules.enumerated()), id: \.offset) { i, rule in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(i + 1).").fontWeight(.bold)
                    Text(MarkdownText.attributed(rule, size: 12 * scale))
                }
                .font(.system(size: 12 * scale))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius)
    }
}
