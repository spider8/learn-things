import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The value figures: inheritance, the `em` that multiplies, and the cut at 1/64.
enum ValueFigures: String, FigureGroup {
    case inheritOrInitial = "inherit-or-initial"
    case emCompounds = "em-compounds"
    case sixtyFourths = "sixty-fourths"

    var body: some View {
        switch self {
        case .inheritOrInitial: InheritFigure()
        case .emCompounds: EmFigure()
        case .sixtyFourths: SixtyFourthsFigure()
        }
    }
}

/// A short number, with the language's decimal comma or point: `12,8`, `187`.
func shortNumber(_ value: Double, _ lang: AppLanguage, digits: Int = 2) -> String {
    let text = String(format: "%.\(digits)f", value)
    let trimmed = text.contains(".") ? String(text.reversed().drop { $0 == "0" }.drop { $0 == "." }.reversed()) : text
    return trimmed.replacing(".", with: lang.t(".", ","))
}

// MARK: - Inherit or start over

/// Four elements, each inside the other, and what each one declares. `nil` is nothing declared.
nonisolated struct InheritSketch: Hashable, Sendable {
    enum Source: Sendable { case declared, inherited, initial }
    enum Gift: Hashable, CaseIterable, Sendable { case navy, crimson, margin, inheritMargin, nothing
        var css: String? {
            switch self {
            case .navy: "color: navy"
            case .crimson: "color: crimson"
            case .margin: "margin-left: 24px"
            case .inheritMargin: "margin-left: inherit"
            case .nothing: nil
            }
        }
    }

    struct Computed: Equatable, Sendable {
        let color: String
        let colorSource: Source
        let margin: Int
        let marginSource: Source
    }

    static let tags = ["body", "div", "p", "b"]
    static let colors: [String: UInt32] = ["black": 0x000000, "navy": 0x000080, "crimson": 0xDC143C]

    var color: [String?] = [nil, "navy", nil, nil]
    /// 24 is `24px`; -1, the word `inherit`.
    var margin: [Int?] = [nil, 24, nil, nil]
    var marginInherits = false

    mutating func give(_ gift: Gift, to node: Int) {
        switch gift {
        case .navy: color[node] = "navy"
        case .crimson: color[node] = "crimson"
        case .margin: margin[node] = 24
        case .inheritMargin: margin[node] = -1
        case .nothing: color[node] = nil; margin[node] = nil
        }
    }

    var computed: [Computed] {
        var out: [Computed] = []
        for i in Self.tags.indices {
            let up = out.last
            let own = margin[i]
            let inherits = own == -1 || own == nil && marginInherits
            out.append(Computed(color: color[i] ?? up?.color ?? "black", colorSource: color[i] != nil ? .declared : .inherited,
                                margin: inherits ? up?.margin ?? 0 : own ?? 0,
                                marginSource: own == 24 ? .declared : inherits ? .inherited : .initial))
        }
        return out
    }

    /// Each element's `style`, for the test to build the same page.
    func style(_ node: Int) -> String {
        var parts: [String] = []
        if let color = color[node] { parts.append("color: \(color)") }
        if let margin = margin[node] { parts.append("margin-left: " + (margin == -1 ? "inherit" : "\(margin)px")) }
        return parts.joined(separator: "; ")
    }
}

private struct InheritFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sketch = InheritSketch()
    @State private var gift = InheritSketch.Gift.crimson

    var body: some View {
        let s = scale.figureScale
        let computed = sketch.computed
        VStack(spacing: 16) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Declare", "Declarar"), selection: $gift, options: InheritSketch.Gift.allCases.map { ($0, $0.css ?? lang.t("clear", "limpar")) })
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 26) {
                    tree(computed).fixedSize()
                    page(computed).frame(width: 250 * s)
                }
                VStack(alignment: .leading, spacing: 16) {
                    tree(computed)
                    page(computed)
                }
            }
            Toggle(isOn: $sketch.marginInherits) { FigureNote(lang.t("What if `margin` were inherited?", "E se `margin` se herdasse?"), color: Theme.text) }
                .toggleStyle(.namedSwitch)
                .figureControls()
        }
        .motionSafeAnimation(.snappy(duration: 0.35), value: sketch)
    }

    private func tree(_ computed: [InheritSketch.Computed]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PartLabel(lang.t("Click an element to give it the declaration", "Clique num elemento para lhe dar a declaração"))
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    FigureTitle("color", mono: true)
                    FigureTitle("margin-left", mono: true)
                }
                ForEach(computed.indices, id: \.self) { i in
                    GridRow {
                        Button { sketch.give(gift, to: i) } label: { CodeChip(InheritSketch.tags[i]) }
                            .buttonStyle(.plain)
                            .padding(.leading, CGFloat(i) * 14 * scale.figureScale)
                        badge(computed[i].color, computed[i].colorSource, swatch: InheritSketch.colors[computed[i].color])
                        badge("\(computed[i].margin)px", computed[i].marginSource, swatch: nil)
                    }
                }
            }
        }
    }

    private func badge(_ value: String, _ source: InheritSketch.Source, swatch: UInt32?) -> some View {
        let tint = switch source {
        case .declared: EngineInk.css
        case .inherited: Theme.pass
        case .initial: Theme.tertiary
        }
        return HStack(spacing: 5) {
            if let swatch {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color(hex: swatch)).strokeBorder(Theme.tertiary)
                    .frame(width: 13 * scale.figureScale, height: 13 * scale.figureScale)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: source == .declared ? .bold : .regular, design: .monospaced))
                    .foregroundStyle(Theme.text)
                HStack(spacing: 3) {
                    if source == .inherited { Image(systemName: "arrow.turn.right.down").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(tint) }
                    PartLabel(name(source), tint: tint).fixedSize()
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(minWidth: 96 * scale.figureScale, alignment: .leading)
        .background(tint.opacity(source == .initial ? 0.04 : 0.13), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func name(_ source: InheritSketch.Source) -> String {
        switch source {
        case .declared: lang.t("declared", "declarada")
        case .inherited: lang.t("inherited", "herdada")
        case .initial: lang.t("initial", "inicial")
        }
    }

    /// The boxes one inside the other, each set in by its margin.
    private func page(_ computed: [InheritSketch.Computed]) -> some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let left = computed.indices.map { i in computed[...i].map(\.margin).reduce(0, +) }
        return VStack(alignment: .leading, spacing: 6) {
            PartLabel(lang.t("On the page", "Na página"))
            VStack(alignment: .leading, spacing: 6) {
                ForEach(computed.indices, id: \.self) { i in
                    HStack(spacing: 0) {
                        // Each band is the margin of one level: together, they say where the box starts.
                        ForEach(0...i, id: \.self) { level in
                            Rectangle()
                                .fill(level == i ? EngineInk.css.opacity(0.35) : Color.black.opacity(0.07))
                                .frame(width: CGFloat(computed[level].margin) * s)
                        }
                        Text(verbatim: "<\(InheritSketch.tags[i])>")
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: i == 3 ? .bold : .regular, design: .serif))
                            .foregroundStyle(Color(hex: InheritSketch.colors[computed[i].color] ?? 0))
                            .padding(.leading, 4)
                        Spacer(minLength: 4)
                        Text(verbatim: "\(left[i])px")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.62))
                    }
                    .frame(height: 24 * s)
                }
            }
            .padding(8)
            .background(.white, in: shape)
            .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.5)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Where each one starts: ", "Onde cada um começa: ") + left.indices.map { "\(InheritSketch.tags[$0]) \(left[$0])px" }.joined(separator: ", "))
    }
}

// MARK: - The em that multiplies

/// `font-size` on three levels, each a child of the previous one, inside a 16px `body`.
nonisolated struct EmSketch: Hashable, Sendable {
    enum Unit: String, CaseIterable, Sendable { case em, percent = "%", rem }
    static let root = 16.0
    static let tags = ["div", "p", "span"]

    var unit = Unit.em
    /// In tenths: 15 is 1.5.
    var tenths = 15
    var onlyFirst = false

    var css: String { unit == .percent ? "\(tenths * 10)%" : "\(tenths / 10).\(tenths % 10)\(unit.rawValue)" }

    var sizes: [Double] {
        var sizes: [Double] = [], up = Self.root
        for i in Self.tags.indices {
            if i == 0 || !onlyFirst { up = (unit == .rem ? Self.root : up) * Double(tenths) / 10 }
            sizes.append(up)
        }
        return sizes
    }
}

private struct EmFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var sketch = EmSketch()

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Unit", "Unidade"), selection: $sketch.unit, options: EmSketch.Unit.allCases.map { ($0, $0.rawValue) })
                LabeledSlider(name: "font-size", value: sketch.css, position: Binding { Double(sketch.tenths) } set: { sketch.tenths = Int($0.rounded()) }, range: 8...15)
            }
            VStack(alignment: .leading, spacing: 6) {
                level(-1)
                ForEach(EmSketch.tags.indices, id: \.self) { i in level(i) }
            }
            .frame(width: 330 * s, alignment: .leading)
            Toggle(lang.t("Declare it on the div only", "Declarar só no div"), isOn: $sketch.onlyFirst)
                .toggleStyle(.namedSwitch)
                .figureControls()
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        }
        .motionSafeAnimation(.snappy(duration: 0.3), value: sketch)
    }

    /// Level -1 is the `body`, which declares nothing: it is where the arithmetic starts.
    private func level(_ i: Int) -> some View {
        let s = scale.figureScale
        let sizes = [EmSketch.root] + sketch.sizes
        let size = sizes[i + 1]
        let declares = i == 0 || i > 0 && !sketch.onlyFirst
        let factor = shortNumber(Double(sketch.tenths) / 10, lang)
        let sum = sketch.unit == .rem ? "16 × \(factor)" + lang.t(", from the html", ", do html")
            : "\(shortNumber(sizes[max(i, 0)], lang)) × \(factor)" + lang.t(", from the parent", ", do pai")
        return HStack(spacing: 10) {
            CodeChip(i < 0 ? "body" : EmSketch.tags[i], lit: i >= 0).frame(width: 52 * s, alignment: .leading)
            Text(verbatim: "Aa")
                .font(.system(size: size * s, design: .serif))
                .foregroundStyle(Theme.text)
                .fixedSize()
                .frame(width: 78 * s, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "\(shortNumber(size, lang))px")
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(declares ? accent : i < 0 ? Theme.secondary : Theme.pass)
                PartLabel(declares ? sum : i < 0 ? lang.t("declares nothing", "não declara nada") : lang.t("inherits the pixels", "herda os pixels"))
            }
        }
        .padding(.leading, CGFloat(i + 1) * 14 * s)
        .frame(height: [32, 40, 52, 66][i + 1] * s)
        .accessibilityElement(children: .combine)
    }
}

/// A slider with its name and value above it.
struct LabeledSlider: View {
    @Environment(\.textScale) private var scale
    let name: String
    let value: String
    @Binding var position: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                PartLabel(name)
                Text(value)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize()
            }
            Slider(value: $position, in: range)
                .figureControls()
                .accessibilityLabel(name)
                .accessibilityValue(value)
        }
        .frame(width: 180 * scale.figureScale)
    }
}

// MARK: - The 1/64

/// The engine's cut: every length drops to the 1/64 below.
nonisolated enum SixtyFourths {
    static func cut(_ value: Double) -> Double { (value * 64).rounded(.towardZero) / 64 }
}

private struct SixtyFourthsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var fits = false
    @State private var value = 2.925
    @State private var word = 120.01

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Example", "Exemplo"), selection: $fits, options: [
                (false, lang.t("one length", "um comprimento")), (true, lang.t("does the line fit?", "a linha cabe?")),
            ])
            if fits {
                Ruler(value: $word, start: 120, ticks: 4)
                FigureNote(fitting, color: Theme.text, reserving: [longest], lines: .center)
            } else {
                Ruler(value: $value, start: 2, ticks: 64)
                FigureNote(cutting, color: Theme.text, reserving: [longest], lines: .center)
            }
        }
    }

    private var longest: String { lang.t("The word takes the line to `120.034px`, kept as `120.03125px`: 2 × 1/64 over. It does not fit in the 120px line, and it wraps.", "A palavra leva a linha a `120,034px`, guardado como `120,03125px`: passa 2 × 1/64. Não cabe na linha de 120px e desce.") }

    private var cutting: String {
        let kept = SixtyFourths.cut(value), whole = Int(kept), rest = Int((kept - Double(whole)) * 64)
        let mark = rest == 0 ? "\(whole)" : "\(whole) + \(rest)/64"
        return lang.t("`\(shortNumber(value, lang, digits: 4))px` falls to \(mark), which is `\(shortNumber(kept, lang, digits: 6))px`.",
                      "`\(shortNumber(value, lang, digits: 4))px` cai em \(mark), que é `\(shortNumber(kept, lang, digits: 6))px`.")
    }

    private var fitting: String {
        let kept = SixtyFourths.cut(word), over = Int((kept - 120) * 64)
        let start = lang.t("The word takes the line to `\(shortNumber(word, lang, digits: 4))px`, kept as `\(shortNumber(kept, lang, digits: 6))px`", "A palavra leva a linha a `\(shortNumber(word, lang, digits: 4))px`, guardado como `\(shortNumber(kept, lang, digits: 6))px`")
        return over == 0 ? start + lang.t(". It **fits** in the 120px line.", ". **Cabe** na linha de 120px.")
            : start + lang.t(": \(over) × 1/64 over. It **does not fit** in the 120px line, and it wraps.", ": passa \(over) × 1/64. **Não cabe** na linha de 120px e desce.")
    }
}

/// A stretch of the number line with a tick every 1/64. The point can be dragged, and the stored
/// value drops to the tick below.
private struct Ruler: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Binding var value: Double
    let start: Double
    let ticks: Int
    private let whole = 64

    var body: some View {
        let s = scale.figureScale
        GeometryReader { proxy in
            // Half of the largest label, so that it stays above the dot even at the ends.
            let inset = 36 * s
            let width = proxy.size.width - inset * 2
            let unit = width / CGFloat(ticks)
            let at = { (v: Double) in inset + CGFloat((v - start) * Double(whole)) * unit }
            let kept = SixtyFourths.cut(value)
            let base = 74 * s
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: inset, y: base))
                    path.addLine(to: CGPoint(x: inset + width, y: base))
                    for i in 0...ticks {
                        let x = inset + CGFloat(i) * unit
                        let tall = i % 16 == 0 || ticks <= 8 ? 16.0 : i % 4 == 0 ? 11 : 7
                        path.move(to: CGPoint(x: x, y: base))
                        path.addLine(to: CGPoint(x: x, y: base + tall * s))
                    }
                }
                .stroke(Theme.secondary, lineWidth: 1)
                // The leftover: what is lost between the tick and the value.
                Rectangle().fill(Theme.warn.opacity(0.5))
                    .frame(width: max(at(value) - at(kept), 0), height: 12 * s)
                    .offset(x: at(kept), y: base - 12 * s)
                Capsule().fill(accent).frame(width: 3, height: 34 * s).offset(x: at(kept) - 1.5, y: base - 12 * s)
                    .motionSafeAnimation(.snappy(duration: 0.18), value: kept)
                Circle().fill(Theme.text).frame(width: 14 * s, height: 14 * s).offset(x: at(value) - 7 * s, y: base - 38 * s)
                Rectangle().fill(Theme.text).frame(width: 1.5, height: 26 * s).offset(x: at(value) - 0.75, y: base - 26 * s)
                label(shortNumber(value, lang, digits: 4), weight: .bold, tint: Theme.text)
                    .position(x: at(value), y: base - 54 * s)
                ForEach(labels, id: \.self) { i in
                    label(name(i), weight: .regular, tint: Theme.secondary)
                        .position(x: inset + CGFloat(i) * unit, y: base + 32 * s)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let raw = start + Double((drag.location.x - inset) / unit) / Double(whole)
                let end = start + Double(ticks) / Double(whole)
                value = min(max((raw * 1000).rounded() / 1000, start), end)
            })
        }
        .frame(height: 118 * s)
        .frame(maxWidth: 620 * s)
        .accessibilityElement()
        .accessibilityLabel(lang.t("Ruler in 1/64 of a pixel", "Régua em 1/64 de pixel"))
        .accessibilityValue(lang.t("\(shortNumber(value, lang, digits: 4)), kept as \(shortNumber(SixtyFourths.cut(value), lang, digits: 6))",
                                   "\(shortNumber(value, lang, digits: 4)), guardado como \(shortNumber(SixtyFourths.cut(value), lang, digits: 6))"))
        .accessibilityAdjustableAction { direction in
            let end = start + Double(ticks) / Double(whole)
            value = min(max(((value + (direction == .increment ? 0.005 : -0.005)) * 1000).rounded() / 1000, start), end)
        }
    }

    private var labels: [Int] { ticks > 8 ? [0, 16, 32, 48, 64] : Array(0...ticks) }

    private func name(_ i: Int) -> String {
        let whole = i % self.whole == 0
        return whole ? shortNumber(start + Double(i / self.whole), lang) : "\(ticks > 8 ? "" : "+")\(i)/64"
    }

    private func label(_ text: String, weight: Font.Weight, tint: Color) -> some View {
        Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced))
            .foregroundStyle(tint)
            .fixedSize()
    }
}
