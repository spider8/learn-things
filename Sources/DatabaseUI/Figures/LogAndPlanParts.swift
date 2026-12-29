import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// As peças que as figuras de consulta, durabilidade e isolamento dividem.

/// Uma etiqueta em fonte de código.
struct FigureTag: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint: Color?
    var size: CGFloat = 12
    /// Ainda não vale: só o contorno, tracejado.
    var hollow = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: tint == nil ? .regular : .semibold, design: .monospaced))
            .foregroundStyle(tint ?? Theme.text)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background((tint ?? Theme.tertiary).opacity(hollow ? 0 : 0.14), in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: hollow ? [3, 3] : [])))
    }
}

/// Uma página do arquivo: o número em cima, o que ela guarda embaixo.
struct PageCard<Content: View>: View {
    @Environment(\.textScale) private var scale
    enum Look { case idle, lit, pending }

    let title: String
    var badge: String?
    let tint: Color
    var look = Look.idle
    private let content: Content

    init(_ title: String, badge: String? = nil, tint: Color, look: Look = .idle, @ViewBuilder content: () -> Content) {
        self.title = title
        self.badge = badge
        self.tint = tint
        self.look = look
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(title).foregroundStyle(look == .lit ? tint : Theme.secondary).fontWeight(look == .lit ? .semibold : .regular)
                Spacer(minLength: 2)
                if let badge { Text(badge).foregroundStyle(tint).fontWeight(.semibold).monospacedDigit().contentTransition(.numericText()) }
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
            .lineLimit(1)
            content
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(look == .lit ? 0.24 : look == .idle ? 0.08 : 0), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 0.95 : 0.4), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .pending ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}

/// O que se conclui de um momento da figura, com o símbolo e a cor do veredito.
struct FigureVerdict: View {
    @Environment(\.textScale) private var scale
    enum Kind { case good, bad, wait }

    let kind: Kind
    let text: String
    var reserving: [String] = []

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            FigureNote(text, color: Theme.text, reserving: reserving)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(tint.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.4)))
    }

    private var symbol: String {
        switch kind {
        case .good: "checkmark.circle.fill"
        case .bad: "xmark.octagon.fill"
        case .wait: "arrow.counterclockwise.circle.fill"
        }
    }

    private var tint: Color {
        switch kind {
        case .good: Theme.pass
        case .bad: Theme.fail
        case .wait: Theme.warn
        }
    }
}

/// Um número grande que anda com os passos, e o nome dele.
struct FigureCount: View {
    @Environment(\.textScale) private var scale
    let value: String
    let name: String
    var tint = Theme.text

    var body: some View {
        VStack(spacing: 0) {
            Text(value)
                .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(name)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
