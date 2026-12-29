import LearnCore
import LearnUI
import SwiftUI

// As peças que as figuras do HTTP dividem: as cores por papel, a fita de bytes e os controles.

/// Uma cor por papel, a mesma em todas as figuras do HTTP.
enum HTTPInk {
    static let startLine = TokenPalette.identifier
    static let field = TokenPalette.type
    /// O CR LF que fecha uma linha, e o que mais só marca tamanho.
    static let lineEnd = TokenPalette.number
    static let body = TokenPalette.string
    /// O que chegou e ainda espera.
    static let waiting = Theme.warn

    /// Os três fluxos do HTTP/2: html, css e imagem.
    static func stream(_ id: Int) -> Color {
        switch id {
        case 1: TokenPalette.identifier
        case 3: TokenPalette.keyword
        default: TokenPalette.type
        }
    }
}

/// Como um byte aparece na fita.
struct WireInk: Equatable {
    var tint: Color?
    /// Forte é o byte já resolvido; fraco, o que só tem a cor.
    var strong = false
    /// Um byte que ainda não chegou, ou que ninguém leu.
    var faint = false
}

/// Uma linha de bytes legíveis, um caractere por byte. CR e LF aparecem como teclas, e um corte abre a
/// fita naquele ponto.
struct WireLine: View {
    @Environment(\.textScale) private var scale
    let bytes: String
    /// A posição do primeiro byte desta linha no fluxo.
    var start = 0
    var cuts: Set<Int> = []
    var ink: (Int) -> WireInk
    /// Recebe a borda mais perto do clique.
    var onCut: ((Int) -> Void)?

    var body: some View {
        FlowLayout(spacing: 0) {
            // Por escalar, e não por caractere: `\r\n` é um caractere só em Swift.
            ForEach(Array(bytes.unicodeScalars.enumerated()), id: \.offset) { i, scalar in
                cell(scalar, at: start + i)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(bytes.replacing("\r\n", with: " CR LF"))
    }

    @ViewBuilder
    private func cell(_ scalar: Unicode.Scalar, at position: Int) -> some View {
        let s = scale.figureScale, ink = ink(position)
        let mark = scalar == "\r" ? "CR" : scalar == "\n" ? "LF" : nil
        let tint = ink.tint ?? Theme.tertiary
        let width = (mark == nil ? 7.9 : 19) * s
        Group {
            if let mark {
                Text(verbatim: mark)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(ink.faint ? Theme.tertiary : HTTPInk.lineEnd)
                    .frame(width: width - 2 * s, height: 16 * s)
                    .overlay(RoundedRectangle(cornerRadius: 3.5 * s, style: .continuous).strokeBorder((ink.faint ? Theme.tertiary : HTTPInk.lineEnd).opacity(0.5)))
            } else {
                Text(verbatim: scalar == " " ? "·" : String(scalar))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: ink.strong ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(scalar == " " ? Theme.tertiary : ink.faint ? Theme.secondary : Theme.text)
            }
        }
        .frame(width: width, height: 22 * s)
        .background(ink.faint ? .clear : tint.opacity(ink.strong ? 0.3 : 0.14))
        .overlay(alignment: .bottom) { Rectangle().fill(tint.opacity(ink.faint ? 0.25 : ink.strong ? 0.9 : 0.5)).frame(height: ink.strong ? 2 : 1) }
        .opacity(ink.faint ? 0.6 : 1)
        .contentShape(.rect)
        .onTapGesture { point in onCut?(point.x < width / 2 ? position : position + 1) }
        .padding(.leading, cuts.contains(position) ? 11 * s : 0)
        .overlay(alignment: .leading) {
            if cuts.contains(position) {
                Capsule().fill(HTTPInk.waiting).frame(width: 2.5, height: 26 * s).padding(.leading, 4 * s)
            }
        }
    }
}

/// Um controle com o nome e o valor dele.
struct HTTPSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    let text: String
    /// O maior texto que o valor pode ter, para a régua não mudar de largura.
    var widest: String?

    var body: some View {
        // Com letra grande o nome sobe para cima da régua: numa linha só ele alargava o capítulo.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { name; ruler; amount }
            VStack(alignment: .leading, spacing: 4) {
                name
                HStack(spacing: 10) { ruler; amount }
            }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .controlSize(.small)
    }

    private var name: some View { Text(label).foregroundStyle(Theme.secondary).fixedSize() }

    private var ruler: some View {
        Slider(value: Binding(get: { Double(value) }, set: { value = min(max(Int(($0 / Double(step)).rounded()) * step, range.lowerBound), range.upperBound) }),
               in: Double(range.lowerBound)...Double(range.upperBound))
            .frame(minWidth: 80, idealWidth: 80, maxWidth: 220)
            .accessibilityLabel(label)
            .accessibilityValue(text)
    }

    private var amount: some View {
        ZStack(alignment: .leading) {
            Text(widest ?? text).hidden()
            Text(text).foregroundStyle(Theme.text)
        }
        .fontWeight(.semibold)
        .monospacedDigit()
        .fixedSize()
    }
}

/// Um controle com o nome na frente.
struct LabeledControl<Control: View>: View {
    @Environment(\.textScale) private var scale
    let label: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize()
            control
        }
    }
}

/// O que uma cor quer dizer, em palavras.
struct InkKey: View {
    @Environment(\.textScale) private var scale
    let name: String
    let tint: Color
    var dashed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        HStack(spacing: 5) {
            shape.fill(tint.opacity(dashed ? 0.08 : 0.3))
                .overlay(shape.strokeBorder(tint, style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 2] : [])))
                .frame(width: 12 * scale.figureScale, height: 12 * scale.figureScale)
            FigureNote(name)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// Um veredito curto, com o símbolo dizendo o mesmo que a cor.
struct Verdict: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let text: String
    let tint: Color
    var reserving: [String] = []

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            FigureNote(text, color: Theme.text, reserving: reserving)
        }
    }
}

extension View {
    /// A caixa de um painel pequeno, tingida pelo papel do que está dentro.
    func inkBox(_ tint: Color, lit: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return background(tint.opacity(lit ? 0.12 : 0.04), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.55 : 0.2)))
    }
}
