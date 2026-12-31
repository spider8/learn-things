import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// What the figures of the text, screen and modes share: the measured width, the named slider, the
// scene of nodes linked by lines and the numbers.

/// Draws with the width the figure has.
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

/// A slider with its name and value.
struct NamedSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let text: String
    /// The longest text the value can have, so the slider doesn't change width.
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
        .figureControls()
    }
}

/// A short figure text: a number, a label, the name of a piece.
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

/// A line between two points, with vertical ends. Changing a point animates the line there.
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

/// A scene in its own units, which shrinks or grows until it fits. The fonts inside use `zoom`.
struct NodeStage<Content: View>: View {
    @Environment(\.textScale) private var scale
    let size: CGSize
    /// How much the scene grows on a wide card.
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
            .figureDescription(spoken)
    }

    /// A font that follows the scene without getting smaller than the app's minimum.
    static func font(_ size: CGFloat, _ zoom: CGFloat, weight: Font.Weight = .regular, mono: Bool = false) -> Font {
        .system(size: max(size * zoom, Theme.minimumSize), weight: weight, design: mono ? .monospaced : .default).monospacedDigit()
    }
}

extension AppLanguage {
    /// A large number spelled out: "10 billion".
    func short(_ n: Double) -> String {
        n < 10_000 ? number(Int(n.rounded())) : n.formatted(.number.notation(.compactName).precision(.significantDigits(1...3)).locale(locale))
    }
}

/// A key pressed in the figure, with what it means below when there is something to say.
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

/// A terminal screen: rows of fixed-width letters, the cursor, and the highlighted rows.
struct TerminalRows: View {
    @Environment(\.textScale) private var scale
    let rows: [String]
    var cursor: TextPos?
    var inserting = false
    var lit: Set<Int> = []
    var litTint = Theme.warn
    /// How many letters of width the screen reserves.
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
