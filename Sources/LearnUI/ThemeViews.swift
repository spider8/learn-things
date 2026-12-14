import SwiftUI

public extension View {
    /// Cartão do conteúdo: véu e fio de borda, sem vidro (o vidro fica para a camada de controles).
    func card(radius: CGFloat = Theme.cardRadius, fill: Color = Theme.fill) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape).overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// Rótulo em caixa alta e monoespaçado. O Parsers espaça as letras um pouco menos.
public struct LabelText: View {
    let text: String
    let color: Color
    let lines: Int
    let tracking: CGFloat

    public init(_ text: String, color: Color = Theme.secondary, lines: Int = 1, tracking: CGFloat = 1.2) {
        self.text = text
        self.color = color
        self.lines = lines
        self.tracking = tracking
    }

    public var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label())
            .tracking(tracking)
            .foregroundStyle(color)
            .lineLimit(lines)
    }
}

/// Barra flutuante de ações: botões em vidro num só contêiner, para o vidro se fundir quando
/// eles ficam próximos.
public struct ActionBar<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: spacing) {
            HStack(spacing: spacing) { content }
        }
    }
}

/// Atalho exibido ao lado do rótulo de um botão.
public struct KeyHint: View {
    let keys: String

    public init(keys: String) { self.keys = keys }

    public var body: some View {
        Text(keys)
            .font(.subheadline)
            .opacity(0.85)
    }
}
