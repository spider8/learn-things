import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// O que as figuras do texto, da tela e dos modos dividem: a largura medida, a régua com nome, a cena
// de nós ligados por linhas e os números.

/// Desenha com a largura que a figura tem.
struct Measured<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

/// Uma régua com o nome e o valor dela.
struct NamedSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let text: String
    /// O maior texto que o valor pode ter, para a régua não mudar de largura.
    let widest: String

    var body: some View {
        HStack(spacing: 10) {
            Text(label).foregroundStyle(Theme.secondary).fixedSize()
            Slider(value: Binding(get: { Double(value) }, set: { value = min(max(Int($0.rounded()), range.lowerBound), range.upperBound) }),
                   in: Double(range.lowerBound)...Double(range.upperBound))
                .frame(minWidth: 80, maxWidth: 280)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            ZStack(alignment: .leading) {
                Text(widest).hidden()
                Text(text).foregroundStyle(Theme.text)
            }
            .fontWeight(.semibold)
            .monospacedDigit()
            .fixedSize()
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .controlSize(.small)
    }
}

/// Um texto curto de figura: número, etiqueta, nome de uma peça.
struct Tag: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color = Theme.secondary
    var size: CGFloat = 11
    var weight = Font.Weight.regular
    var mono = false

    init(_ text: String, color: Color = Theme.secondary, size: CGFloat = 11, weight: Font.Weight = .regular, mono: Bool = false) {
        self.text = text
        self.color = color
        self.size = size
        self.weight = weight
        self.mono = mono
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: mono ? .monospaced : .default).monospacedDigit())
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// Uma linha entre dois pontos, com as pontas na vertical. Mudar um ponto anima a linha até lá.
struct Wire: Shape {
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let bend = (to.y - from.y) * 0.45
            path.move(to: from)
            path.addCurve(to: to, control1: CGPoint(x: from.x, y: from.y + bend), control2: CGPoint(x: to.x, y: to.y - bend))
        }
    }
}

/// Uma cena em medidas próprias, que encolhe ou cresce até caber. As fontes de dentro usam o `zoom`.
struct NodeStage<Content: View>: View {
    @Environment(\.textScale) private var scale
    let size: CGSize
    /// Até quanto a cena cresce num cartão largo.
    var growth: CGFloat = 1.2
    let spoken: String
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        Color.clear
            .aspectRatio(size.width / size.height, contentMode: .fit)
            .frame(maxWidth: size.width * growth * scale.figureScale)
            .overlay {
                GeometryReader { proxy in
                    ZStack(alignment: .topLeading) { content(proxy.size.width / size.width) }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }

    /// Uma fonte que acompanha a cena sem ficar menor que o mínimo do app.
    static func font(_ size: CGFloat, _ zoom: CGFloat, weight: Font.Weight = .regular, mono: Bool = false) -> Font {
        .system(size: max(size * zoom, Theme.minimumSize), weight: weight, design: mono ? .monospaced : .default).monospacedDigit()
    }
}

extension AppLanguage {
    /// Um número com os separadores do idioma.
    func number(_ n: Int) -> String { n.formatted(.number.locale(locale)) }

    /// Um número grande por extenso: "10 bilhões".
    func short(_ n: Double) -> String {
        n < 10_000 ? number(Int(n.rounded())) : n.formatted(.number.notation(.compactName).precision(.significantDigits(1...3)).locale(locale))
    }
}

/// Uma tecla que se aperta na figura, com o que ela quer dizer embaixo quando há o que dizer.
struct KeyButton: View {
    @Environment(\.textScale) private var scale
    let key: String
    var meaning: String?
    var tint = FigureInk.verb
    let press: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: press) {
            VStack(spacing: 5) {
                Keycap(key: key, tint: enabled ? tint : nil, size: 14)
                if let meaning {
                    Text(verbatim: meaning)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(enabled ? Theme.text : Theme.tertiary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2, reservesSpace: true)
                }
            }
            .opacity(enabled ? 1 : 0.45)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(meaning.map { "\(key), \($0)" } ?? key)
    }
}

/// Uma tela de terminal: linhas de letras de mesma largura, o cursor, e as linhas acesas.
struct TerminalRows: View {
    @Environment(\.textScale) private var scale
    let rows: [String]
    var cursor: TextPos?
    var inserting = false
    var lit: Set<Int> = []
    var litTint = Theme.warn
    /// Quantas letras a tela reserva de largura.
    let columns: Int

    static let letter = CGSize(width: 8.6, height: 20)

    var body: some View {
        let s = scale.figureScale, letter = CGSize(width: (Self.letter.width * s).rounded(), height: Self.letter.height * s)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { row, text in
                Text(verbatim: text.isEmpty ? " " : text)
                    .foregroundStyle(text == "~" ? Theme.tertiary : Theme.text)
                    .font(.system(size: 13 * s, design: .monospaced))
                    .kerning(letter.width - 13 * s * 0.6181640625)
                    .fixedSize()
                    .frame(width: CGFloat(columns) * letter.width, height: letter.height, alignment: .leading)
                    .background(alignment: .leading) {
                        if cursor?.row == row {
                            RoundedRectangle(cornerRadius: 2).fill(FigureInk.verb.opacity(inserting ? 1 : 0.42))
                                .frame(width: inserting ? 2 : letter.width, height: letter.height - 2)
                                .offset(x: CGFloat(cursor?.col ?? 0) * letter.width)
                        }
                    }
                    .padding(.horizontal, 7)
                    .background { Rectangle().fill(litTint.opacity(lit.contains(row) ? 0.26 : 0)) }
            }
        }
        .padding(.vertical, 6)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rows.map(visibleText).joined(separator: ", "))
    }
}
