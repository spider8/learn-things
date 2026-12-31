import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Inside text: bytes and runes, the verb that formats it and the cost of concatenating it.
enum TextFigures: String, FigureGroup {
    case verb = "verb-anatomy"
    case utf8 = "utf8-bytes"
    case concat = "concat-cost"

    var body: some View {
        switch self {
        case .verb: VerbAnatomyFigure()
        case .utf8: UTF8BytesFigure()
        case .concat: ConcatCostFigure()
        }
    }
}

// MARK: - Letters, runes and bytes

private struct UTF8BytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureStep) private var photographed
    @State private var typed: String?
    @State private var chosen: Int?

    private static let split = "e\u{301}"
    private var word: String { lang.t("née", "pão") }
    private var text: String { photographed.map { [word, "👨‍👩‍👧", Self.split, lang.t("jalapeño purée", "programação")][min($0, 3)] } ?? typed ?? word }

    var body: some View {
        let whole = TypedText(text), letters = whole.shown, runes = letters.flatMap(\.runes)
        let selected = runes.first { $0.offset == chosen } ?? runes.first { $0.bytes.count > 1 } ?? runes.first
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                TextField(lang.t("Text", "Texto"), text: Binding(get: { text }, set: { show($0) }))
                    .accessibilityLabel(lang.t("Text", "Texto"))
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                    .multilineTextAlignment(.center)
                    .frame(width: 190 * scale.figureScale)
                FlowLayout(spacing: 6) {
                    ForEach(["Go", word, "🐹", "👨‍👩‍👧", Self.split], id: \.self) { example in
                        Button(example == Self.split ? lang.t("é in two runes", "é de duas runas") : example) { show(example) }
                            .disabled(example == text)
                    }
                }
                .figureControls()
            }
            FlowLayout(spacing: 10) {
                ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                    VStack(spacing: 5) {
                        Text(verbatim: letter.text == " " ? "␣" : letter.text)
                            .font(Theme.scaled(21, scale: scale, maxFactor: 1.4, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                        FlowLayout(spacing: 7) {
                            ForEach(letter.runes) { rune in runeCell(rune, selected: rune.offset == selected?.offset) }
                        }
                    }
                    .fixedSize(horizontal: letter.runes.count < 3, vertical: false)
                    .padding(7)
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
                }
            }
            if whole.hidden > 0 {
                Text(verbatim: lang.t("… and \(whole.hidden) more, counted below", "… e mais \(whole.hidden), já na conta de baixo"))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
            }
            FlowLayout(spacing: 8) {
                counter(lang.t("letters on screen", "letras na tela"), whole.letterCount)
                counter("utf8.RuneCountInString(s)", whole.runeCount)
                counter("len(s)", whole.byteCount)
            }
            if let selected { opened(selected) }
        }
        .glides(text, over: 0.25)
        .glides(selected?.offset, over: 0.25)
    }

    private func show(_ new: String) {
        typed = new
        chosen = nil
    }

    private func counter(_ name: String, _ count: Int) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: name).foregroundStyle(Theme.secondary)
            Text(verbatim: "\(count)").fontWeight(.bold).monospacedDigit().foregroundStyle(Theme.text)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: name.contains("(") ? .monospaced : .default))
        .fixedSize()
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func runeCell(_ rune: RuneSketch, selected: Bool) -> some View {
        let tint = GoInk.rune(rune.bytes.count), shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Button { chosen = rune.offset } label: {
            VStack(spacing: 4) {
                Text(verbatim: rune.name)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(tint)
                HStack(spacing: 3) {
                    ForEach(Array(rune.bytes.enumerated()), id: \.offset) { _, byte in
                        Text(verbatim: String(format: "%02x", byte.value))
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .frame(width: 25 * scale.figureScale, height: 25 * scale.figureScale)
                            .background(tint.opacity(selected ? 0.34 : 0.16), in: shape)
                    }
                }
            }
            .fixedSize()
            .padding(5)
            .background(tint.opacity(selected ? 0.12 : 0), in: shape)
            .overlay(shape.strokeBorder(selected ? tint : .clear, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(rune.name), \(rune.bytes.map { String(format: "%02x", $0.value) }.joined(separator: " "))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The rune's bytes in binary: what is marker and what is number.
    private func opened(_ rune: RuneSketch) -> some View {
        let tint = GoInk.rune(rune.bytes.count)
        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                ForEach(Array(rune.bytes.enumerated()), id: \.offset) { _, byte in
                    HStack(spacing: 0) {
                        Text(verbatim: byte.prefix).foregroundStyle(GoInk.now)
                        Text(verbatim: byte.payload).foregroundStyle(tint)
                    }
                    .fixedSize()
                }
            }
            .font(Theme.scaled(rune.bytes.count > 3 ? 12.5 : 15, scale: scale, maxFactor: 1.3, weight: .semibold, design: .monospaced))
            HStack(spacing: 7) {
                Text(verbatim: rune.bytes.map(\.payload).joined(separator: " ")).foregroundStyle(tint)
                Text(verbatim: "=").foregroundStyle(Theme.secondary)
                Text(verbatim: "\(rune.number)").foregroundStyle(Theme.text)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.3, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            FigureNote(note(rune), reserving: [note(RuneSketch.runes(of: "ã")[0]), note(RuneSketch.runes(of: "a")[0])], lines: .center).frame(maxWidth: 520)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ rune: RuneSketch) -> String {
        let count = rune.bytes.count
        guard count > 1 else {
            return lang.t("It starts with `0`: the rune is this byte alone, with the same number as in ASCII.", "Começa com `0`: a runa é este byte só, com o mesmo número do ASCII.")
        }
        let first = rune.bytes[0].prefix
        return lang.t("`\(first)` announces a rune of \(count) bytes, and `10` marks each continuation. The remaining bits, joined, are the number \(rune.name).",
                      "`\(first)` anuncia uma runa de \(count) bytes, e `10` marca cada continuação. Os bits que sobram, juntos, são o número \(rune.name).")
    }
}

// MARK: - The parts of the verb

private struct VerbAnatomyFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var built = VerbSketch(value: .decimal, precision: 2)

    private var sketch: VerbSketch {
        switch photographed {
        case 1: VerbSketch(value: .text, left: true, width: 6, precision: 2)
        case 2: VerbSketch(value: .integer, width: 3)
        case 3: VerbSketch(value: .decimal, zeros: true, precision: 2)
        default: built
        }
    }

    var body: some View {
        let sketch = sketch
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Value", "Valor"), selection: Binding(get: { sketch.value }, set: { built.value = $0 }), options: VerbSketch.Value.allCases.map { ($0, $0.literal) })
            GoSnippet(code: sketch.call, reserving: ["fmt.Printf(\"%-010.2s\", \"café\")"])
            verb(sketch)
            result(sketch)
            controls(sketch)
            FigureNote(note(sketch), reserving: notes, lines: .center).frame(maxWidth: 520)
        }
        .glides(sketch, over: 0.25)
    }

    private func verb(_ sketch: VerbSketch) -> some View {
        let names = [
            lang.t("start", "começo"), lang.t("left", "esquerda"), lang.t("zeros", "zeros"), lang.t("width", "largura"),
            sketch.value == .text ? lang.t("cuts", "corta") : lang.t("places", "casas"),
            sketch.value == .text ? lang.t("text", "texto") : sketch.value == .integer ? lang.t("integer", "inteiro") : lang.t("number", "número"),
        ]
        let tints = [GoInk.now, GoInk.pointer, GoInk.type, GoInk.function, GoInk.text, GoInk.value]
        return HStack(spacing: 5) {
            ForEach(Array(sketch.parts.enumerated()), id: \.offset) { i, part in
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                VStack(spacing: 4) {
                    Text(verbatim: part.isEmpty ? " " : part)
                        .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .frame(maxWidth: .infinity, minHeight: 32 * scale.figureScale)
                        .background(tints[i].opacity(part.isEmpty ? 0 : 0.2), in: shape)
                        .overlay(shape.strokeBorder(part.isEmpty ? Theme.hairline : tints[i].opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: part.isEmpty ? [3, 3] : [])))
                    Text(verbatim: names[i])
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(part.isEmpty ? Theme.tertiary : Theme.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .frame(maxWidth: 62 * scale.figureScale)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.verb)
    }

    private func result(_ sketch: VerbSketch) -> some View {
        let characters = Array(sketch.result), missing = sketch.missing
        return HStack(spacing: 3) {
            ForEach(Array(characters.enumerated()), id: \.offset) { i, character in
                let filler = sketch.left ? i >= characters.count - missing : i < missing
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                let tint = filler ? GoInk.function : GoInk.value
                Text(verbatim: character == " " ? "␣" : String(character))
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: filler ? .regular : .semibold, design: .monospaced))
                    .foregroundStyle(filler ? tint : Theme.text)
                    .frame(width: 27 * scale.figureScale, height: 34 * scale.figureScale)
                    .background(tint.opacity(filler ? 0.07 : 0.2), in: shape)
                    .overlay(shape.strokeBorder(tint.opacity(filler ? 0.5 : 0.6), style: StrokeStyle(lineWidth: 1, dash: filler ? [3, 3] : [])))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.result)
    }

    private func controls(_ sketch: VerbSketch) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 18) {
                Toggle(lang.t("left", "à esquerda"), isOn: $built.left)
                Toggle(lang.t("zeros", "zeros"), isOn: $built.zeros)
            }
            .toggleStyle(.namedSwitch)
            GoKnob(label: lang.t("width", "largura"), value: $built.width, range: 0...10, text: sketch.width == 0 ? lang.t("none", "sem") : nil, tint: GoInk.function)
            GoKnob(label: sketch.value == .text ? lang.t("cuts", "corta") : lang.t("places", "casas"), value: Binding(get: { built.precision ?? -1 }, set: { built.precision = $0 < 0 ? nil : $0 }), range: -1...4,
                   text: sketch.precision == nil ? lang.t("none", "sem") : nil, tint: GoInk.text)
                .disabled(sketch.value == .integer)
                .opacity(sketch.value == .integer ? 0.4 : 1)
        }
        .figureControls()
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .frame(maxWidth: 380 * scale.figureScale)
    }

    private var notes: [String] {
        [VerbSketch(value: .decimal, precision: 2), VerbSketch(value: .decimal, left: true, zeros: true, precision: 2), VerbSketch(value: .integer, width: 3), VerbSketch(value: .text, width: 0, precision: 2)].map(note)
    }

    private func note(_ sketch: VerbSketch) -> String {
        let count = sketch.content.count
        if sketch.left, sketch.zeros, sketch.missing > 0 {
            return lang.t("With `-`, the `0` has no effect: what is missing goes at the end, as spaces.", "Com o `-`, o `0` não tem efeito: o que falta vai no fim, em espaços.")
        }
        if sketch.width > 0, sketch.missing == 0 {
            return lang.t("`\(sketch.content)` already takes \(count): the width is a minimum, and never cuts.", "`\(sketch.content)` já ocupa \(count): a largura é um mínimo, e nunca corta.")
        }
        if sketch.missing > 0 {
            return sketch.value == .decimal
                ? lang.t("The value takes \(count), counting the point and the places. \(sketch.missing) more to reach \(sketch.width).", "O valor ocupa \(count), contando o ponto e as casas. \(sketch.missing == 1 ? "Falta" : "Faltam") \(sketch.missing) para \(sketch.width).")
                : lang.t("The value takes \(lang.many(count, "rune", "runes", "runa", "runas")). \(sketch.missing) more to reach \(sketch.width).", "O valor ocupa \(lang.many(count, "rune", "runes", "runa", "runas")). \(sketch.missing == 1 ? "Falta" : "Faltam") \(sketch.missing) para \(sketch.width).")
        }
        if sketch.value == .text, let precision = sketch.precision, precision < 4 {
            return lang.t("In a text, `.\(precision)` cuts: at most \(lang.many(precision, "rune comes", "runes come", "runa", "runas")) out.", "Num texto, o `.\(precision)` corta: \(precision == 1 ? "sai" : "saem") no máximo \(lang.many(precision, "rune", "runes", "runa", "runas")).")
        }
        return lang.t("With no width, the value comes out with nothing around it.", "Sem largura, o valor sai sem nada em volta.")
    }
}

// MARK: - The cost of concatenating

private struct ConcatCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var moved = 1000

    private var rounds: Int { photographed.map { [1000, 200, 1][min($0, 2)] } ?? moved }

    var body: some View {
        let cost = ConcatCost(rounds: rounds)
        VStack(spacing: 14) {
            GoKnob(label: lang.t("rounds", "voltas"), value: Binding(get: { rounds }, set: { moved = $0 }), range: 1...1000, text: lang.number(rounds))
                .frame(maxWidth: 380 * scale.figureScale)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) { lanes(cost) }.frame(minWidth: 560 * scale.figureScale)
                VStack(spacing: 16) { lanes(cost) }
            }
            FigureNote(note(cost), reserving: [note(ConcatCost(rounds: 1000)), note(ConcatCost(rounds: 1))], lines: .center).frame(maxWidth: 520)
        }
    }

    private func note(_ cost: ConcatCost) -> String {
        guard cost.built > 0 else {
            return lang.t("With so few rounds, neither one copies almost anything.", "Com tão poucas voltas, nenhum dos dois copia quase nada.")
        }
        return lang.t("The painted area is what was copied: \(lang.number(cost.concatenated / cost.built)) times more with `+=`.",
                      "A área pintada é o que foi copiado: \(lang.number(cost.concatenated / cost.built)) vezes mais com o `+=`.")
    }

    @ViewBuilder private func lanes(_ cost: ConcatCost) -> some View {
        lane("s += \"a\"", copied: cost.concatenated, detail: lang.t("one copy per round", "uma cópia por volta"), tint: Theme.warn) { size in
            // Each iteration copies everything that already exists: a ramp.
            Path { path in
                let end = CGFloat(cost.rounds) / 1000
                path.move(to: CGPoint(x: 0, y: size.height))
                path.addLine(to: CGPoint(x: end * size.width, y: size.height * (1 - end)))
                path.addLine(to: CGPoint(x: end * size.width, y: size.height))
                path.closeSubpath()
            }
        }
        let copies = cost.growths.count - 1
        lane("b.WriteString(\"a\")", copied: cost.built, detail: copies == 1 ? lang.t("1 copy", "1 cópia") : lang.t("\(copies) copies", "\(copies) cópias"), tint: GoInk.value) { size in
            Path { path in
                for growth in cost.growths where growth.copied > 0 {
                    let part = CGFloat(growth.copied) / 1000
                    path.addRect(CGRect(x: part * size.width, y: size.height * (1 - part), width: max(size.width / 1000, 2), height: size.height * part))
                }
            }
        }
    }

    private func lane(_ code: String, copied: Int, detail: String, tint: Color, shape: @escaping (CGSize) -> Path) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            GoSnippet(code: code, size: 12)
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    Path { path in
                        path.move(to: .zero)
                        path.addLine(to: CGPoint(x: 0, y: proxy.size.height))
                        path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height))
                    }
                    .stroke(Theme.tertiary.opacity(0.6))
                    shape(proxy.size).fill(tint.opacity(0.55))
                    shape(proxy.size).stroke(tint, lineWidth: 1)
                }
            }
            .frame(height: 104 * scale.figureScale)
            HStack {
                Text(verbatim: lang.t("round 1", "volta 1"))
                Spacer()
                Text(verbatim: lang.t("round 1,000", "volta 1.000"))
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.tertiary)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(verbatim: lang.number(copied)).font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit()).foregroundStyle(tint)
                Text(verbatim: lang.t("bytes copied, \(detail)", "bytes copiados, \(detail)")).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
