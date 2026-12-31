import AppKit
import CodeCore
import CodeUI
import LearnCore
import LearnUI
import SwiftUI

// What the text tool figures share: each role's color, the text rail with highlighted spans, the
// controls and the command output.

/// One color per role in the guide figures. The role is also written in the drawing.
enum ToolInk {
    static let program = TokenPalette.identifier
    static let argument = TokenPalette.type
    /// The span a pattern found.
    static let hit = TokenPalette.op
    /// What the command compares: the key of `sort`, `join` and `uniq`.
    static let key = TokenPalette.number
    /// What the step is looking at.
    static let now = Theme.warn
    /// What the program keeps from one line to the next.
    static let kept = TokenPalette.keyword
    static let goesOut = Theme.pass
    static let lost = Theme.fail

    private static let cycle = [TokenPalette.identifier, TokenPalette.string, TokenPalette.number, TokenPalette.keyword, TokenPalette.type, TokenPalette.op]
    /// Neighboring parts of the same line, each with its own number.
    static func part(_ index: Int) -> Color { cycle[((index % cycle.count) + cycle.count) % cycle.count] }
}

/// Data or short code, on a single line.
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

/// The role of a part of the drawing.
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

/// The command the figure is showing, colored as in the examples.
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

/// A command option that toggles on and off.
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

/// The field where the learner puts their own example.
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
            LimitedField($text, upTo: .characters(limit)) {
                TextField(label, text: $0)
                    .accessibilityLabel(label)
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .autocorrectionDisabled()
                    .labelsHidden()
            }
            .frame(maxWidth: width * scale.figureScale)
        }
    }
}

/// A figure's text: one of the examples, which changes with the language, or what the learner typed.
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

/// A text for the figure: one of the examples, or whatever is typed.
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

/// The stroke between two pieces. It moves along when they change place.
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

/// What the command prints, line by line, with the exit code. Lines beyond `rows` turn into a count.
struct ToolOutput: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let lines: [String]
    /// How many lines are reserved, so the figure doesn't change height.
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

/// The exit code, with the color and the word.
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

// MARK: Place

/// Draws knowing the figure's width.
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

/// A fixed area where each piece says where it goes, with `spot`. Changing the place moves the piece there.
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
    /// - anchor: the point of the piece that lands on `x`, `y`.
    func spot(_ x: CGFloat, _ y: CGFloat, _ anchor: UnitPoint = .topLeading) -> some View {
        layoutValue(key: Spot.self, value: .init(x: x, y: y, anchor: anchor))
    }

    /// Fills the whole rectangle.
    func spot(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 0), height: max(rect.height, 0)).spot(rect.minX, rect.minY)
    }

    /// Animates the change, unless the learner has asked for reduced motion.
    func glides(_ value: some Equatable) -> some View { modifier(Glides(value: value)) }

    /// A piece's box in its role color.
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

// MARK: Text rail

/// A line of text with highlighted spans and a cursor. Each character takes the same width, so a
/// span that changes size moves to its new place. What doesn't fit goes to another line, or is cut
/// if `clips`.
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
    /// Between which characters the reading is.
    var cursor: Int?
    let width: CGFloat
    var size: CGFloat
    /// Spaces become a middle dot.
    var showsSpaces: Bool
    /// What is outside the spans is faded.
    var faint: Bool
    var clips: Bool
    /// Reserves the label line and the cursor line even when there are none.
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

    /// Which character a line cut at `per` letters starts from: the beginning, or wherever the span
    /// still shows, with a bit of what comes after. The starting character becomes an ellipsis.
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
                // The end of the line stays on the same row as the last character.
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
