import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// A paragraph with `margin-left: 2em` and the width and font that the learner chooses, on the
/// parent for both controls. The test checks each stage against the engine's `cascade`,
/// `computeStyle`, and `layoutBlock`.
nonisolated struct ValueStages: Hashable, Sendable {
    enum Width: String, CaseIterable, Sendable { case half = "50%", ems = "10em", auto }
    enum Font: String, CaseIterable, Sendable { case none = "", double = "2em", percent = "150%" }

    var parentWidth = 784
    var parentFont = 16
    var width = Width.half
    var font = Font.none

    static let properties = ["width", "margin-left", "font-size"]
    static let margin = "2em"

    var style: String { "width: \(width.rawValue); margin-left: \(Self.margin)" + (font == .none ? "" : "; font-size: \(font.rawValue)") }

    /// The font, the margin, and the width in pixels, all three with the arithmetic each one needs.
    var fontSize: Double { Double(parentFont) * (font == .none ? 1 : font == .double ? 2 : 1.5) }
    var marginSize: Double { 2 * fontSize }
    var usedWidth: Double {
        switch width {
        case .half: Double(parentWidth) / 2
        case .ems: 10 * fontSize
        case .auto: Double(parentWidth) - marginSize
        }
    }

    enum Value: Equatable, Sendable { case word(String), pixels(Double), none }
    enum Stage: Int, CaseIterable, Sendable { case cascaded, specified, computed, used, actual, actualRetina }

    func values(_ stage: Stage) -> [Value] {
        switch stage {
        case .cascaded: [.word(width.rawValue), .word(Self.margin), font == .none ? .none : .word(font.rawValue)]
        case .specified: [.word(width.rawValue), .word(Self.margin), font == .none ? .pixels(fontSize) : .word(font.rawValue)]
        case .computed: [width == .ems ? .pixels(usedWidth) : .word(width.rawValue), .pixels(marginSize), .pixels(fontSize)]
        case .used: [.pixels(usedWidth), .pixels(marginSize), .pixels(fontSize)]
        case .actual: snapped(1)
        case .actualRetina: snapped(2)
        }
    }

    /// Both edges of the box go to the nearest screen pixel, and the width is what is left between
    /// them. The parent starts on a whole pixel. The type isn't rounded: its drawing is
    /// antialiased.
    private func snapped(_ density: Double) -> [Value] {
        let left = (marginSize * density).rounded() / density
        let right = ((marginSize + usedWidth) * density).rounded() / density
        return [.pixels(right - left), .pixels(left), .pixels(fontSize)]
    }
}

struct ValueStagesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var sketch = ValueStages()

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                LabeledSlider(name: lang.t("parent: width", "pai: width"), value: "\(sketch.parentWidth)px",
                              position: Binding { Double(sketch.parentWidth) } set: { sketch.parentWidth = Int($0.rounded()) }, range: 200...784)
                LabeledSlider(name: lang.t("parent: font-size", "pai: font-size"), value: "\(sketch.parentFont)px",
                              position: Binding { Double(sketch.parentFont) } set: { sketch.parentFont = Int($0.rounded()) }, range: 10...32)
            }
            FlowLayout(spacing: 10) {
                FigurePicker(label: "width", selection: $sketch.width, options: ValueStages.Width.allCases.map { ($0, $0.rawValue) })
                FigurePicker(label: "font-size", selection: $sketch.font, options: ValueStages.Font.allCases.map { ($0, $0 == .none ? lang.t("not declared", "não declarado") : $0.rawValue) })
            }
            ViewThatFits(in: .horizontal) {
                grid(notes: true)
                grid(notes: false)
            }
        }
    }

    private func grid(notes: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(ValueStages.properties, id: \.self) { name in
                    Text(name)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .gridColumnAlignment(.center)
                }
                if notes { Color.clear.frame(width: 1, height: 1) }
            }
            ForEach(ValueStages.Stage.allCases, id: \.self) { stage in
                if stage == .used { divider(columns: notes ? 5 : 4) }
                row(stage, notes: notes)
            }
        }
    }

    /// The line that the whole chapter explains: what needs layout and what doesn't.
    private func divider(columns: Int) -> some View {
        HStack(spacing: 8) {
            PartLabel(lang.t("from here down, only with layout", "daqui para baixo, só com o layout"), tint: EngineInk.layout).fixedSize()
            Rectangle().fill(EngineInk.layout.opacity(0.7)).frame(height: 1.5)
        }
        .padding(.vertical, 4)
        .gridCellColumns(columns)
        .gridCellUnsizedAxes(.horizontal)
    }

    private func row(_ stage: ValueStages.Stage, notes: Bool) -> some View {
        let values = sketch.values(stage)
        let before = ValueStages.Stage(rawValue: stage.rawValue - 1).map { sketch.values(stage == .actualRetina ? .used : $0) }
        return GridRow {
            VStack(alignment: .leading, spacing: 1) {
                FigureTitle(name(stage))
                Text(maker(stage).text)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: maker(stage).code ? .monospaced : .default))
                    .foregroundStyle(Theme.secondary)
            }
            .fixedSize()
            ForEach(values.indices, id: \.self) { column in
                cell(values[column], changed: before.map { $0[column] != values[column] } ?? false)
            }
            if notes { FigureNote(note(stage)).fixedSize().padding(.leading, 8) }
        }
        .accessibilityElement(children: .combine)
    }

    private func name(_ stage: ValueStages.Stage) -> String {
        switch stage {
        case .cascaded: lang.t("cascaded", "em cascata")
        case .specified: lang.t("specified", "especificado")
        case .computed: lang.t("computed", "computado")
        case .used: lang.t("used", "usado")
        case .actual, .actualRetina: lang.t("actual", "real")
        }
    }

    private func maker(_ stage: ValueStages.Stage) -> (text: String, code: Bool) {
        switch stage {
        case .cascaded: ("cascade", true)
        case .specified, .computed: ("computeStyle", true)
        case .used: ("layoutBlock", true)
        case .actual: (lang.t("1x screen", "tela 1x"), false)
        case .actualRetina: (lang.t("2x screen", "tela 2x"), false)
        }
    }

    private func note(_ stage: ValueStages.Stage) -> String {
        switch stage {
        case .cascaded: lang.t("only what the sheets picked", "só o que as folhas escolheram")
        case .specified: sketch.font == .none ? lang.t("inheritance fills the gap", "a herança preenche o vazio") : lang.t("nothing was missing", "não faltava nada")
        case .computed: sketch.width == .ems ? lang.t("every `em` becomes pixels", "todo `em` vira pixels") : lang.t("`\(sketch.width.rawValue)` has to wait", "`\(sketch.width.rawValue)` tem de esperar")
        case .used:
            switch sketch.width {
            case .half: lang.t("half of the parent", "metade do pai")
            case .ems: lang.t("already known", "já se sabia")
            case .auto: lang.t("what the margin leaves", "o que a margem deixa")
            }
        case .actual: lang.t("edges on whole pixels", "bordas em pixels inteiros")
        case .actualRetina: lang.t("edges on half pixels", "bordas em meios pixels")
        }
    }

    private func cell(_ value: ValueStages.Value, changed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let text = switch value {
        case .word(let word): word
        case .pixels(let pixels): shortNumber(pixels, lang) + "px"
        case .none: "—"
        }
        return Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: changed ? .bold : .regular, design: .monospaced))
            .foregroundStyle(changed ? accent : Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: 76 * scale.figureScale, height: 34 * scale.figureScale)
            .background(changed ? accent.opacity(0.16) : Theme.fill, in: shape)
            .overlay(shape.strokeBorder(changed ? accent.opacity(0.6) : .clear))
            .accessibilityLabel(value == .none ? lang.t("nothing", "nada") : text)
    }
}
