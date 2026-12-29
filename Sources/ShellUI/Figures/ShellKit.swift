import CodeCore
import CodeUI
import LearnCore
import LearnUI
import SwiftUI

// O que as figuras do curso dividem: a cor de cada papel, os textos, os controles e a área em que cada
// peça diz o lugar dela.

/// Uma cor por papel, a mesma em todas as figuras do curso. O papel também vai escrito no desenho.
enum ShellInk {
    /// Um programa, o nome de um comando.
    static let program = TokenPalette.identifier
    static let argument = TokenPalette.type
    /// O que as aspas protegem.
    static let quoted = TokenPalette.string
    /// O que uma variável guarda, e o que veio dela.
    static let value = TokenPalette.number
    /// O que um padrão de nomes de arquivo achou.
    static let glob = TokenPalette.op
    /// Uma cópia do shell, um processo filho.
    static let copy = TokenPalette.keyword
    static let error = Theme.fail
    /// O que o passo está olhando.
    static let now = Theme.warn
}

/// Um pedaço de código ou de dado, na fonte de código.
struct Mono: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var size: CGFloat
    var weight: Font.Weight

    init(_ text: String, color: Color = Theme.text, size: CGFloat = 12.5, weight: Font.Weight = .regular) {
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

/// O papel de uma peça, em poucas palavras.
struct SmallText: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var strong: Bool

    init(_ text: String, color: Color = Theme.secondary, strong: Bool = false) {
        self.text = text
        self.color = color
        self.strong = strong
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: strong ? .semibold : .regular).monospacedDigit())
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// Um comando colorido como nos exemplos do capítulo.
struct ScriptText: View {
    @Environment(\.textScale) private var scale
    @Environment(\.codeLanguage) private var language
    let code: String
    var size: CGFloat

    init(_ code: String, size: CGFloat = 13) {
        self.code = code
        self.size = size
    }

    var body: some View {
        Text(CodePalette.editor.attributed(code, spans: language?.highlight(code) ?? [], size: size * scale.figureScale))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// O que o terminal mostra, num quadro do tamanho do texto.
struct ScreenText: View {
    let title: String
    let text: String
    var tint: Color
    /// As outras coisas que podem aparecer ali, para a figura não mudar de altura.
    var reserving: [String]

    init(_ title: String, _ text: String, tint: Color = Theme.text, reserving: [String] = []) {
        self.title = title
        self.text = text
        self.tint = tint
        self.reserving = reserving
    }

    var body: some View {
        VStack(spacing: 5) {
            SmallText(title)
            ZStack(alignment: .topLeading) {
                ForEach(reserving, id: \.self) { line($0).hidden() }
                line(text)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(minWidth: 120, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        }
        .accessibilityElement(children: .combine)
    }

    private func line(_ text: String) -> some View {
        WrappingMono(text.isEmpty ? " " : text, color: tint)
    }
}

/// Texto de código que quebra a linha quando não cabe.
struct WrappingMono: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color
    var size: CGFloat

    init(_ text: String, color: Color = Theme.text, size: CGFloat = 12) {
        self.text = text
        self.color = color
        self.size = size
    }

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// O resultado, com símbolo, cor e palavra.
struct Verdict: View {
    @Environment(\.textScale) private var scale
    enum Kind { case good, bad, warn, plain }
    let kind: Kind
    let text: String
    /// Os outros resultados possíveis: a altura do maior fica guardada.
    var reserving: [String]

    init(_ kind: Kind, _ text: String, reserving: [String] = []) {
        self.kind = kind
        self.text = text
        self.reserving = reserving
    }

    private var tint: Color {
        switch kind {
        case .good: Theme.pass
        case .bad: Theme.fail
        case .warn: Theme.warn
        case .plain: Theme.secondary
        }
    }

    private var symbol: String {
        switch kind {
        case .good: "checkmark.circle.fill"
        case .bad: "xmark.circle.fill"
        case .warn: "exclamationmark.triangle.fill"
        case .plain: "circle"
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(reserving, id: \.self) { row($0).hidden().accessibilityHidden(true) }
            row(text)
        }
    }

    private func row(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            FigureNote(text, color: kind == .plain ? Theme.secondary : tint)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Um interruptor pequeno com o nome dele.
struct SmallSwitch: View {
    @Environment(\.textScale) private var scale
    let label: String
    var mono = false
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(MarkdownText.attributed(label, size: max(12 * scale.figureScale, Theme.minimumSize)))
                .foregroundStyle(Theme.text)
                .fixedSize()
        }
        .toggleStyle(.namedSwitch)
        .figureControls(from: .mini)
        .fixedSize()
    }
}

/// O campo em que o aluno digita o exemplo dele.
struct SketchField: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var text: String
    var limit = 40
    var width: CGFloat = 300

    var body: some View {
        TextField(label, text: Binding { text } set: {
            // Ao ganhar o foco, o campo devolve o próprio texto: isso não é digitar um exemplo.
            let new = String($0.filter { !$0.isNewline }.prefix(limit))
            if new != text { text = new }
        })
            .textFieldStyle(.roundedBorder)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .autocorrectionDisabled()
            .frame(maxWidth: width * scale.figureScale)
            .accessibilityLabel(label)
    }
}

/// Os exemplos prontos de uma figura que também tem um campo. Com um texto do aluno no campo, nenhum exemplo fica
/// marcado; escolher um apaga o que ele digitou.
struct SamplePicker: View {
    @Environment(\.appLanguage) private var lang
    let label: String
    let titles: [String]
    @Binding var choice: Int
    @Binding var typed: String?

    var body: some View {
        FigurePicker(label: label, selection: Binding { typed == nil ? choice : -1 } set: { if $0 >= 0 { choice = $0; typed = nil } },
                     options: titles.enumerated().map { ($0, $1) } + (typed == nil ? [] : [(-1, lang.t("yours", "o seu"))]))
    }
}

/// Um caractere no meio de uma nota, como código. A crase pede duas em volta.
func charCode(_ char: Character) -> String { char == "`" ? "`` ` ``" : "`\(char)`" }

// MARK: Lugar e movimento

/// Desenha com a largura que a figura tem.
struct WithWidth<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 { content(width).frame(minWidth: 0, maxWidth: .infinity) }
        }
    }
}

private struct Pin: LayoutValueKey {
    struct Value: Equatable {
        var point = CGPoint.zero
        var anchor = UnitPoint.topLeading
    }

    static let defaultValue = Value()
}

/// Uma área de tamanho fixo em que cada peça diz o lugar dela com `pin`. Mudar o lugar anima a peça até lá.
struct PinBoard: Layout {
    let size: CGSize

    init(_ width: CGFloat, _ height: CGFloat) { size = CGSize(width: max(width, 0), height: max(height, 0)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let pin = view[Pin.self]
            view.place(at: CGPoint(x: bounds.minX + pin.point.x, y: bounds.minY + pin.point.y), anchor: pin.anchor, proposal: .unspecified)
        }
    }
}

extension View {
    /// - anchor: o ponto da peça que cai em `x`, `y`.
    func pin(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Pin.self, value: .init(point: CGPoint(x: x, y: y), anchor: anchor))
    }

    func pin(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).pin(rect.minX, rect.minY)
    }

    /// Anima a mudança, a menos que o aluno tenha pedido menos movimento.
    func moves(_ value: some Equatable, _ animation: Animation = .smooth(duration: 0.4)) -> some View {
        modifier(Moves(value: value, animation: animation))
    }

    /// A caixa de uma peça, tingida pelo papel dela.
    func inkBox(_ tint: Color, lit: Bool = true, dashed: Bool = false, radius: CGFloat = Theme.rowRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(tint.opacity(lit ? 0.16 : 0.05), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.65 : 0.3), style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }
}

private struct Moves<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    let value: Value
    let animation: Animation

    func body(content: Content) -> some View { content.animation(still ? nil : animation, value: value) }
}

/// Uma seta que anda quando uma ponta muda de lugar.
struct WireArrow: Shape {
    var from: CGPoint
    var to: CGPoint
    /// Quanto a curva sai na horizontal antes de virar; zero é uma reta.
    var bend: CGFloat = 0
    var head: CGFloat = 6

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let side: CGFloat = to.x >= from.x ? 1 : -1
        let before = bend == 0 ? from : CGPoint(x: to.x - side * bend, y: to.y)
        return Path { path in
            path.move(to: from)
            if bend == 0 { path.addLine(to: to) } else { path.addCurve(to: to, control1: CGPoint(x: from.x + side * bend, y: from.y), control2: before) }
            let angle = atan2(to.y - before.y, to.x - before.x)
            for turn in [-0.5, 0.5] {
                path.move(to: to)
                path.addLine(to: CGPoint(x: to.x - head * cos(angle + turn), y: to.y - head * sin(angle + turn)))
            }
        }
    }
}

/// Como `FigureSteps`, com o passo do lado de fora: tocar numa peça leva a um passo, e trocar o exemplo pode
/// manter o passo em que o aluno está.
struct SteppedFigure<Drawing: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @Binding var step: Int
    let notes: [String]
    var pace: Duration = .milliseconds(1800)
    /// Os botões e a explicação em cima, para um desenho alto não os empurrar para fora da tela.
    var controlsFirst = false
    @ViewBuilder let drawing: (Int) -> Drawing

    var body: some View {
        let current = min(photographed ?? step, notes.count - 1)
        VStack(spacing: 14) {
            if controlsFirst {
                player(current)
                note(current)
            }
            drawing(current)
                .animation(still ? nil : .smooth(duration: 0.45), value: step)
            if !controlsFirst {
                note(current)
                player(current)
            }
        }
    }

    private func note(_ current: Int) -> some View {
        FigureNote(notes[current], reserving: notes, lines: .center)
            .frame(maxWidth: 560)
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func player(_ current: Int) -> some View {
        FigurePlayer(step: Binding(get: { current }, set: { step = $0 }), count: notes.count, pace: pace)
    }
}
