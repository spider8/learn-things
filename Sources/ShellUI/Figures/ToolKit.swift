import AppKit
import CodeCore
import CodeUI
import LearnCore
import LearnUI
import SwiftUI

// O que as figuras das ferramentas de texto dividem: a cor de cada papel, o trilho de texto com trechos
// acesos, os controles e a saída do comando.

/// Uma cor por papel nas figuras dos guias. O papel também vai escrito no desenho.
enum ToolInk {
    static let program = TokenPalette.identifier
    static let argument = TokenPalette.type
    /// O trecho que um padrão achou.
    static let hit = TokenPalette.op
    /// O que o comando compara: a chave do `sort`, do `join` e do `uniq`.
    static let key = TokenPalette.number
    /// O que o passo está olhando.
    static let now = Theme.warn
    /// O que o programa guarda de uma linha para a outra.
    static let kept = TokenPalette.keyword
    static let goesOut = Theme.pass
    static let lost = Theme.fail

    private static let cycle = [TokenPalette.identifier, TokenPalette.string, TokenPalette.number, TokenPalette.keyword, TokenPalette.type, TokenPalette.op]
    /// Peças vizinhas de uma mesma linha, cada uma com o número dela.
    static func part(_ index: Int) -> Color { cycle[((index % cycle.count) + cycle.count) % cycle.count] }
}

/// Dado ou código curto, numa linha só.
struct ToolText: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var size: CGFloat
    var weight: Font.Weight

    init(_ text: String, _ color: Color = Theme.text, size: CGFloat = 12, weight: Font.Weight = .regular) {
        self.text = text
        self.color = color
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// O papel de uma parte do desenho.
struct ToolLabel: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var strong: Bool

    init(_ text: String, _ color: Color = Theme.secondary, strong: Bool = false) {
        self.text = text
        self.color = color
        self.strong = strong
    }

    var body: some View {
        Text(MarkdownText.attributed(text, size: max(11 * scale.figureScale, Theme.minimumSize)))
            .fontWeight(strong ? .semibold : .regular)
            .monospacedDigit()
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// O comando que a figura está mostrando, colorido como nos exemplos.
struct ToolCommand: View {
    @Environment(\.textScale) private var scale
    @Environment(\.codeLanguage) private var language
    let code: String
    var size: CGFloat

    init(_ code: String, size: CGFloat = 13) {
        self.code = code
        self.size = size
    }

    var body: some View {
        let points = max(size * scale.figureScale, Theme.minimumSize)
        Text(CodePalette.editor.attributed(code, spans: language?.highlight(code) ?? [], size: points))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }
}

/// Uma opção de comando que liga e desliga.
struct ToolOption: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var isOn: Bool

    init(_ label: String, _ isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(verbatim: label)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                .fixedSize()
        }
        .toggleStyle(.button)
        .figureControls()
    }
}

/// O campo em que o aluno põe o exemplo dele.
struct ToolField: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var text: String
    var limit: Int
    var width: CGFloat
    var isLabelled: Bool

    init(_ label: String, _ text: Binding<String>, limit: Int = 40, width: CGFloat = 200, isLabelled: Bool = true) {
        self.label = label
        _text = text
        self.limit = limit
        self.width = width
        self.isLabelled = isLabelled
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if isLabelled { ToolLabel(label) }
            TextField(label, text: Binding { text } set: {
                let new = String($0.filter { !$0.isNewline }.prefix(limit))
                if new != text { text = new }
            })
                .accessibilityLabel(label)
                .textFieldStyle(.roundedBorder)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .autocorrectionDisabled()
                .labelsHidden()
                .frame(maxWidth: width * scale.figureScale)
        }
    }
}

/// O texto de uma figura: um dos exemplos, que muda com o idioma, ou o que o aluno digitou.
enum SampleText: Equatable {
    case sample(Int)
    case typed(String)

    func text(_ samples: [String]) -> String {
        switch self {
        case .sample(let index): samples[index]
        case .typed(let text): text
        }
    }
}

/// Um texto para a figura: um dos exemplos, ou o que for digitado.
struct ToolSample: View {
    @Environment(\.appLanguage) private var lang
    let label: String
    let samples: [String]
    @Binding var choice: SampleText
    var limit: Int

    init(_ label: String, _ samples: [String], _ choice: Binding<SampleText>, limit: Int) {
        self.label = label
        self.samples = samples
        _choice = choice
        self.limit = limit
    }

    var body: some View {
        let text = choice.text(samples), known = samples.firstIndex(of: text)
        FlowLayout(spacing: 10) {
            FigurePicker(label: label, selection: Binding { known ?? -1 } set: { choice = .sample(max($0, 0)) },
                         options: samples.enumerated().map { ($0, $1.replacingOccurrences(of: " ", with: "·")) } + (known == nil ? [(-1, lang.t("yours", "o seu"))] : []))
            ToolField(label, Binding { text } set: { new in choice = samples.firstIndex(of: new).map(SampleText.sample) ?? .typed(new) }, limit: limit, width: 170, isLabelled: false)
        }
    }
}

/// O traço entre duas peças. Anda junto quando elas mudam de lugar.
struct Wire: Shape {
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            path.addLine(to: to)
        }
    }
}

/// O que o comando imprime, linha a linha, com o código de saída. As linhas que passam de `rows` viram uma conta.
struct ToolOutput: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let lines: [String]
    /// Quantas linhas ficam reservadas, para a figura não mudar de altura.
    var rows: Int
    var status: Int?

    init(_ title: String, _ lines: [String], rows: Int = 1, status: Int? = nil) {
        self.title = title
        self.lines = lines
        self.rows = max(rows, 1)
        self.status = status
    }

    var body: some View {
        let shown = lines.count > rows ? Array(lines.prefix(rows - 1)) : lines
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                ToolLabel(title)
                Spacer(minLength: 0)
                if let status { ToolStatus(status) }
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(0..<rows, id: \.self) { row in
                    line(row < shown.count ? shown[row] : row == shown.count && lines.count > rows ? lang.t("… and \(lines.count - shown.count) more", "… e mais \(lines.count - shown.count)") : " ",
                         faint: row >= shown.count)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ": " + (lines.isEmpty ? lang.t("nothing", "nada") : lines.joined(separator: "; ")) + (status.map { ", " + ToolStatus.words($0, lang) } ?? ""))
    }

    private func line(_ text: String, faint: Bool) -> some View {
        Text(verbatim: text.isEmpty ? " " : text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(faint ? Theme.secondary : Theme.text)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

/// O código de saída, com a cor e a palavra.
struct ToolStatus: View {
    @Environment(\.appLanguage) private var lang
    let status: Int

    init(_ status: Int) { self.status = status }

    static func words(_ status: Int, _ lang: AppLanguage) -> String { lang.t("exit status \(status)", "código \(status)") }

    var body: some View {
        let tint = status == 0 ? Theme.pass : status == 1 ? Theme.warn : Theme.fail
        ToolLabel(Self.words(status, lang), tint, strong: true)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

// MARK: Lugar

/// Desenha sabendo a largura que a figura tem.
struct MeasuredWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

private struct Spot: LayoutValueKey {
    struct Value: Equatable {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var anchor = UnitPoint.topLeading
    }

    static let defaultValue = Value()
}

/// Uma área fixa em que cada peça diz onde fica, com `spot`. Trocar o lugar leva a peça até lá.
struct SpotBoard: Layout {
    let size: CGSize

    init(_ width: CGFloat, _ height: CGFloat) { size = CGSize(width: max(width, 1), height: max(height, 1)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let spot = view[Spot.self]
            view.place(at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), anchor: spot.anchor, proposal: .unspecified)
        }
    }
}

extension View {
    /// - anchor: o ponto da peça que cai em `x`, `y`.
    func spot(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Spot.self, value: .init(x: x, y: y, anchor: anchor))
    }

    /// Ocupa o retângulo inteiro.
    func spot(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).spot(rect.minX, rect.minY)
    }

    /// Anima a troca, a menos que o aluno tenha pedido menos movimento.
    func glides(_ value: some Equatable) -> some View { modifier(Glides(value: value)) }

    /// A caixa de uma peça na cor do papel dela.
    func toolBox(_ tint: Color, lit: Bool = true, dashed: Bool = false, radius: CGFloat = Theme.rowRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(tint.opacity(lit ? 0.17 : 0.05), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.65 : 0.28), style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }
}

private struct Glides<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    let value: Value

    func body(content: Content) -> some View { content.animation(still ? nil : .smooth(duration: 0.4), value: value) }
}

// MARK: Trilho de texto

/// Uma linha de texto com trechos acesos e um cursor. Cada caractere ocupa a mesma largura, então um trecho que
/// muda de tamanho anda até o lugar novo. O que não cabe desce para outra linha, ou é cortado se `clips`.
struct TextRail: View {
    struct Mark: Identifiable, Equatable {
        let id: Int
        var range: Range<Int>
        var tint: Color
        var label = ""
        var strong = true
    }

    @Environment(\.textScale) private var scale
    let text: [Character]
    var marks: [Mark]
    /// Entre que caracteres a leitura está.
    var cursor: Int?
    let width: CGFloat
    var size: CGFloat
    /// Os espaços viram um ponto no meio.
    var showsSpaces: Bool
    /// O que está fora dos trechos fica apagado.
    var faint: Bool
    var clips: Bool
    /// Guarda a linha dos rótulos e a do cursor mesmo quando não há nenhum.
    var hasLabels: Bool
    var hasCursor: Bool

    init(_ text: String, marks: [Mark] = [], cursor: Int? = nil, width: CGFloat, size: CGFloat = 13, showsSpaces: Bool = false, faint: Bool = false,
         clips: Bool = false, hasLabels: Bool = false, hasCursor: Bool = false) {
        self.text = Array(text)
        self.marks = marks
        self.cursor = cursor
        self.width = width
        self.size = size
        self.showsSpaces = showsSpaces
        self.faint = faint
        self.clips = clips
        self.hasLabels = hasLabels || marks.contains { !$0.label.isEmpty }
        self.hasCursor = hasCursor || cursor != nil
    }

    private var font: CGFloat { max(size * scale.figureScale, Theme.minimumSize) }

    /// De que caractere parte uma linha cortada em `per` letras: do começo, ou de onde o trecho ainda aparece, com um pouco
    /// do que vem depois. O caractere da partida vira reticências.
    nonisolated static func start(of mark: Range<Int>?, in count: Int, per: Int) -> Int {
        guard count > per, let mark, mark.upperBound >= per else { return 0 }
        return max(0, min(mark.upperBound + 4 - per, mark.lowerBound - 1, count - per))
    }

    static func advance(_ font: CGFloat) -> CGFloat { NSFont.monospacedSystemFont(ofSize: font, weight: .regular).maximumAdvancement.width }

    var body: some View {
        let cell = Self.advance(font), per = max(Int(width / cell), 4)
        let cut = clips && text.count > per
        let start = cut ? Self.start(of: marks.first?.range, in: text.count, per: per) : 0
        let more = start + per < text.count
        let shown = cut ? (start > 0 ? ["…"] : [text[0]]) + text[(start + 1)..<(start + per - (more ? 1 : 0))] + (more ? ["…"] : []) : text
        let rows = max((shown.count + per - 1) / per, 1)
        let above: CGFloat = hasCursor ? font * 0.75 : 0, below: CGFloat = hasLabels ? 14 * scale.figureScale : 0
        let tall = font * 1.5, step = above + tall + below + (rows > 1 ? 4 : 0)
        SpotBoard(CGFloat(min(shown.count, per)) * cell + 2, step * CGFloat(rows) - (rows > 1 ? 4 : 0)) {
            ForEach(marks) { mark in
                let first = mark.range.lowerBound - start
                ForEach(0..<rows, id: \.self) { row in
                    let from = max(first, row * per), to = min(mark.range.upperBound - start, (row + 1) * per, shown.count)
                    let hidden = from > to || (from == to && !(mark.range.isEmpty && from / per == row && from <= shown.count))
                    let x = CGFloat(max(from - row * per, 0)) * cell, y = step * CGFloat(row) + above
                    let wide = mark.range.isEmpty ? 3 : max(CGFloat(to - from) * cell, 0)
                    Color.clear
                        .toolBox(mark.tint, lit: mark.strong, radius: 4)
                        .opacity(hidden ? 0 : 1)
                        .spot(CGRect(x: x, y: y, width: hidden ? 0 : wide, height: tall))
                    if !mark.label.isEmpty, !hidden, from == first {
                        ToolLabel(mark.label, mark.tint, strong: true).fixedSize().spot(x + wide / 2, y + tall + 1, .top)
                    }
                }
            }
            ForEach(0..<rows, id: \.self) { row in
                Text(line(shown, row * per..<min((row + 1) * per, shown.count)))
                    .fixedSize()
                    .spot(0, step * CGFloat(row) + above + tall / 2, .leading)
            }
            if let cursor {
                // O fim da linha fica na mesma fileira do último caractere.
                let row = min(cursor / per, rows - 1)
                VStack(spacing: 0) {
                    Image(systemName: "arrowtriangle.down.fill").font(.system(size: font * 0.6)).foregroundStyle(ToolInk.now)
                    Rectangle().fill(ToolInk.now).frame(width: 2, height: tall)
                }
                .spot(CGFloat(cursor - row * per) * cell, step * CGFloat(row) - 1, .top)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(text))
        .accessibilityValue(marks.filter { $0.range.upperBound <= text.count }.map { ($0.label.isEmpty ? "" : $0.label + ": ") + String(text[$0.range]) }.joined(separator: "; "))
    }

    private func line(_ chars: [Character], _ range: Range<Int>) -> AttributedString {
        let lit = faint ? Set(marks.flatMap { Array($0.range) }) : []
        var all = AttributedString()
        for index in range {
            var piece = AttributedString(showsSpaces ? visibleGlyph(chars[index]) : String(chars[index]))
            piece.foregroundColor = showsSpaces && chars[index] == " " ? Theme.tertiary : faint && !lit.contains(index) ? Theme.tertiary : Theme.text
            all += piece
        }
        all.font = .system(size: font, design: .monospaced)
        return all
    }
}
