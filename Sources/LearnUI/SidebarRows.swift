import LearnCore
import SwiftUI

/// Cor de um ícone ou selo numa linha da barra lateral. Na linha selecionada vira branco:
/// sobre o azul da seleção as cores do app somem, ainda mais com "Aumentar contraste".
private struct RowTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

/// Branco na linha selecionada, e a cor do sistema fora dela. O sistema já faz isso, menos no
/// escuro com "Aumentar contraste", em que deixa texto e ícone num azul-claro apagado sobre
/// o azul da seleção. O ícone de um `Label` não herda o estilo do rótulo: leva o seu.
private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

public extension View {
    func rowTint(_ color: Color) -> some View { modifier(RowTint(color: color)) }
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
}

/// Uma linha da barra lateral que é só um título e um símbolo (Visão geral, as ferramentas).
public struct SidebarLabel: View {
    let title: String
    let symbol: String

    public init(title: String, symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

/// O rodapé da barra lateral: quanto do curso já foi feito. `summary` é o que cada curso conta
/// ("3 de 10 peças", "42 %"), à direita do título e lido pelo VoiceOver.
public struct SidebarProgress: View {
    @Environment(\.appLanguage) private var language
    let value: Double
    let total: Double
    let summary: String

    public init(value: Double, total: Double = 1, summary: String) {
        self.value = value
        self.total = total
        self.summary = summary
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(language.t("Progress", "Progresso"))
                Spacer()
                Text(summary).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            ProgressView(value: value, total: total)
                .accessibilityLabel(language.t("Progress", "Progresso"))
                .accessibilityValue(summary)
                .tint(Theme.pass)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}
