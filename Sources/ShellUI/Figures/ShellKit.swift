import CodeCore
import CodeUI
import LearnCore
import LearnUI
import SwiftUI

// What the course's figures share: each role's color, the texts, the controls and the area where
// each piece states its place.

/// One color per role, the same in all the course's figures. The role is also written in the drawing.
enum ShellInk {
    /// A program, the name of a command.
    static let program = TokenPalette.identifier
    static let argument = TokenPalette.type
    /// What quotes protect.
    static let quoted = TokenPalette.string
    /// What a variable holds, and what came from it.
    static let value = TokenPalette.number
    /// What a file name pattern found.
    static let glob = TokenPalette.op
    /// A copy of the shell, a child process.
    static let copy = TokenPalette.keyword
    static let error = Theme.fail
    /// What the step is looking at.
    static let now = Theme.warn
}

/// A piece of code or data, in the code font.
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

/// A piece's role, in a few words.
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

/// A command colored as in the chapter's examples.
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

/// What the terminal shows, in a box the size of the text.
struct ScreenText: View {
    let title: String
    let text: String
    var tint: Color
    /// The other things that may appear there, so the figure doesn't change height.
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

/// Code text that wraps when it doesn't fit.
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

/// The result, with symbol, color and word.
struct Verdict: View {
    @Environment(\.textScale) private var scale
    enum Kind { case good, bad, warn, plain }
    let kind: Kind
    let text: String
    /// The other possible results: the height of the tallest is reserved.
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

/// A small switch with its name.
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

/// The field where the learner types their own example.
struct SketchField: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var text: String
    var limit = 40
    var width: CGFloat = 300

    var body: some View {
        LimitedField($text, upTo: .characters(limit)) {
            TextField(label, text: $0)
                .textFieldStyle(.roundedBorder)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .autocorrectionDisabled()
                .accessibilityLabel(label)
        }
        .frame(maxWidth: width * scale.figureScale)
    }
}

/// The ready-made examples of a figure that also has a field. With the learner's text in the field,
/// no example is selected; picking one erases what they typed.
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

/// A character in the middle of a note, as code. A backtick needs two around it.
func charCode(_ char: Character) -> String { char == "`" ? "`` ` ``" : "`\(char)`" }

// MARK: Place and motion

/// Draws with the width the figure has.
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

/// A fixed-size area where each piece states its place with `pin`. Changing the place animates the
/// piece there.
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
    /// - anchor: the point of the piece that lands on `x`, `y`.
    func pin(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Pin.self, value: .init(point: CGPoint(x: x, y: y), anchor: anchor))
    }

    func pin(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).pin(rect.minX, rect.minY)
    }

    /// Animates the change, unless the learner has asked for reduced motion.
    func moves(_ value: some Equatable, _ animation: Animation = .smooth(duration: 0.4)) -> some View {
        modifier(Moves(value: value, animation: animation))
    }

    /// The box of a piece, tinted by its role.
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

/// An arrow that moves when an end changes place.
struct WireArrow: Shape {
    var from: CGPoint
    var to: CGPoint
    /// How far the curve goes out horizontally before turning; zero is a straight line.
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

/// Like `FigureSteps`, with the step held outside: tapping or clicking a piece leads to a step, and
/// switching the example can keep the step the learner is on.
struct SteppedFigure<Drawing: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @Binding var step: Int
    let notes: [String]
    var pace: Duration = .milliseconds(1800)
    /// The buttons and the explanation on top, so a tall drawing doesn't push them off screen.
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
