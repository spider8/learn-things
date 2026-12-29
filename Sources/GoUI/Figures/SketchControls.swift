import CodeCore
import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

// Os controles e os textos que as figuras do curso dividem: código solto, escolha entre trechos,
// deslizante com nome e valor, e o desenho ao lado do programa.

/// Um trecho de Go colorido, sem número de linha: a chamada viva de uma figura.
struct GoSnippet: View {
    @Environment(\.textScale) private var scale
    let code: String
    var size: CGFloat = 12.5
    /// Os trechos mais compridos que podem aparecer no mesmo lugar.
    var reserving: [String] = []

    var body: some View {
        ViewThatFits(in: .horizontal) {
            block(1)
            block(0.88)
            block(0.8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(code)
    }

    private func block(_ factor: CGFloat) -> some View {
        let points = max(size * factor * scale.figureScale, Theme.minimumSize)
        return ZStack(alignment: .leading) {
            ForEach(reserving, id: \.self) { Self.text($0, points).hidden() }
            Self.text(code, points)
        }
        .fixedSize()
    }

    static func text(_ code: String, _ points: CGFloat) -> Text {
        let code = code.replacingOccurrences(of: "\t", with: "    ")
        return Text(CodePalette.editor.attributed(code, spans: GoLanguage().highlight(code), size: points))
    }
}

/// A escolha entre trechos de código ou frases curtas, em fichas que quebram linha.
struct SnippetChoice<Value: Hashable>: View {
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Binding var selection: Value
    let options: [(value: Value, code: String)]

    var body: some View {
        FlowLayout(spacing: 7) {
            ForEach(options, id: \.value) { option in
                let chosen = option.value == selection
                let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                Button { selection = option.value } label: {
                    GoSnippet.text(option.code, max(12 * scale.figureScale, Theme.minimumSize))
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(chosen ? accent.opacity(0.2) : Theme.fill, in: shape)
                        .overlay(shape.strokeBorder(chosen ? accent : Theme.hairline, lineWidth: chosen ? 1.5 : 1))
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.code)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

/// Um deslizante com o nome e o valor, na cor do que ele muda.
struct GoKnob: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var text: String?
    var tint = Theme.secondary

    var body: some View {
        HStack(spacing: 9) {
            Text(verbatim: label).foregroundStyle(tint).fixedSize()
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), in: Double(range.lowerBound)...Double(range.upperBound))
                .frame(minWidth: 90, maxWidth: 260)
                .accessibilityLabel(label)
                .accessibilityValue(text ?? "\(value)")
            Text(verbatim: text ?? "\(value)")
                .fontWeight(.semibold).monospacedDigit()
                .foregroundStyle(Theme.text)
                .fixedSize()
                .frame(minWidth: 34 * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .controlSize(.small)
    }
}

/// O programa com a linha da vez e, ao lado ou embaixo, o desenho do que ela faz e a saída.
struct SketchStage: View {
    @Environment(\.textScale) private var scale
    let program: String
    let line: Int?
    var fails = false
    let sketch: Sketch
    let size: CGSize
    let spoken: String
    var output: String?
    /// As saídas dos outros passos: a caixa já nasce do tamanho da maior.
    var outputs: [String] = []

    var body: some View {
        MeasuredWidth { width in
            CodeStage(program, line: line, fails: fails) {
                VStack(alignment: .leading, spacing: 12) {
                    SketchView(sketch: sketch, size: size, zoom: min(scale.figureScale, width / size.width), spoken: spoken)
                    if let output {
                        ZStack(alignment: .topLeading) {
                            ForEach(outputs, id: \.self) { FigureOutput($0).hidden().accessibilityHidden(true) }
                            FigureOutput(output)
                        }
                    }
                }
            }
        }
    }
}

extension AppLanguage {
    /// Um número com o separador de milhar do idioma do curso, e não o da região do Mac.
    func number(_ n: Int) -> String {
        let digits = String(abs(n))
        let grouped = digits.enumerated().reduce(into: "") { text, digit in
            if digit.offset > 0, (digits.count - digit.offset).isMultiple(of: 3) { text += t(",", ".") }
            text.append(digit.element)
        }
        return (n < 0 ? "-" : "") + grouped
    }

    func decimal(_ x: Double, _ places: Int) -> String {
        let text = String(format: "%.\(places)f", x)
        return self == .pt ? text.replacingOccurrences(of: ".", with: ",") : text
    }
}
