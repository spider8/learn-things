import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Parte 1, primeira leitura: como o UTF-8 corta um número em bytes, e as quatro contagens de um caractere.

enum SequenceFigure: String, FigureGroup {
    case utf8Bits = "utf8-bits", oneCharacterCounts = "one-character-counts"

    var body: some View {
        switch self {
        case .utf8Bits: Utf8BitsFigure()
        case .oneCharacterCounts: OneCharacterCountsFigure()
        }
    }
}

/// A cor de cada pedaço, na ordem em que aparece.
private let pieceTints = [FigureInk.motion, FigureInk.added, FigureInk.count, FigureInk.object, FigureInk.action]

// MARK: - utf8-bits

/// O número do caractere em bits, cortado em grupos, e cada grupo descendo para o byte dele.
private struct Utf8BitsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var char: Character = "ç"

    private static let options: [Character] = ["u", "ç", "€", "😀"]

    var body: some View {
        let sketch = Utf8Sketch(char.unicodeScalars.first!)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Character", "Caractere"), selection: $char, options: Self.options.map { ($0, String($0)) })
            HStack(spacing: 14) {
                Text(String(char)).font(.system(size: 38 * scale.figureScale))
                VStack(alignment: .leading, spacing: 2) {
                    FigureTitle(sketch.name, mono: true)
                    Tag("= \(lang.number(Int(sketch.scalar.value)))", size: 12)
                }
            }
            .accessibilityElement(children: .combine)
            Measured { width in drawing(sketch, width: width) }
            FigureNote(note(sketch), reserving: Self.options.map { note(Utf8Sketch($0.unicodeScalars.first!)) }, lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: char)
    }

    private func drawing(_ sketch: Utf8Sketch, width: CGFloat) -> some View {
        let s = scale.figureScale, count = sketch.bytes.count
        let gap = 7 * s, high = 26 * s, fall = 44 * s, title = 20 * s
        let bit = min((width - gap * CGFloat(count - 1)) / CGFloat(8 * count), 19 * s)
        let byte = bit * 8, total = byte * CGFloat(count) + gap * CGFloat(count - 1)
        let payloads = sketch.bytes.map { CGFloat($0.payload.count) * bit }
        let numberWidth = payloads.reduce(0, +) + 3 * CGFloat(count - 1)
        let starts = payloads.indices.map { (total - numberWidth) / 2 + payloads[..<$0].reduce(0, +) + 3 * CGFloat($0) }
        let below = title + high + fall
        return ZStack(alignment: .topLeading) {
            LabelText(lang.t("The number, in bits", "O número, em bits")).fixedSize().frame(width: total)
            ForEach(sketch.bytes.indices, id: \.self) { i in
                let part = sketch.bytes[i], tint = pieceTints[i]
                let left = CGFloat(i) * (byte + gap), prefix = CGFloat(part.prefix.count) * bit
                Ribbon(top: starts[i]...(starts[i] + payloads[i]), bottom: (left + prefix)...(left + byte))
                    .fill(tint.opacity(0.13))
                    .frame(width: total, height: fall)
                    .offset(y: title + high)
                bits(part.payload, tint: tint, bit: bit, high: high).offset(x: starts[i], y: title)
                bits(part.prefix, tint: nil, bit: bit, high: high).offset(x: left, y: below)
                bits(part.payload, tint: tint, bit: bit, high: high).offset(x: left + prefix, y: below)
                Tag(String(format: "%02x", part.value), color: Theme.text, size: 15, weight: .bold, mono: true)
                    .frame(width: byte)
                    .offset(x: left, y: below + high + 5)
            }
        }
        .frame(width: total, height: below + high + 26 * s, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.bytes.map { "\($0.prefix) \($0.payload), \(String(format: "%02x", $0.value))" }.joined(separator: "; "))
    }

    private func bits(_ text: String, tint: Color?, bit: CGFloat, high: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, char in
                Text(verbatim: String(char))
                    .font(.system(size: min(max(bit * 0.78, Theme.minimumSize), 14 * scale.figureScale), weight: tint == nil ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(tint == nil ? Theme.secondary : Theme.text)
                    .fixedSize()
                    .frame(width: bit, height: high)
            }
        }
        .background(tint.map { $0.opacity(0.24) } ?? Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint.map { $0.opacity(0.6) } ?? Theme.tertiary, style: StrokeStyle(lineWidth: 1, dash: tint == nil ? [3, 2] : [])))
    }

    private func note(_ sketch: Utf8Sketch) -> String {
        guard sketch.bytes.count > 1 else {
            return lang.t("The prefix `0` says that the character is this one byte. The other seven bits are the number.", "O prefixo `0` diz que o caractere é só este byte. Os outros sete bits são o número.")
        }
        let first = sketch.bytes[0].prefix, count = sketch.bytes.count
        return lang.t("The prefix `\(first)` has \(count) ones: this character takes **\(count) bytes**. Each of the following ones starts with `10`.",
                      "O prefixo `\(first)` tem \(count) uns: este caractere ocupa **\(count) bytes**. Cada um dos seguintes começa por `10`.")
    }
}

/// A faixa que liga um trecho da fileira de cima ao lugar dele na de baixo.
private struct Ribbon: Shape {
    let top: ClosedRange<CGFloat>, bottom: ClosedRange<CGFloat>

    func path(in rect: CGRect) -> Path {
        Path { path in
            let middle = rect.height / 2
            path.move(to: CGPoint(x: top.lowerBound, y: 0))
            path.addLine(to: CGPoint(x: top.upperBound, y: 0))
            path.addCurve(to: CGPoint(x: bottom.upperBound, y: rect.height), control1: CGPoint(x: top.upperBound, y: middle), control2: CGPoint(x: bottom.upperBound, y: middle))
            path.addLine(to: CGPoint(x: bottom.lowerBound, y: rect.height))
            path.addCurve(to: CGPoint(x: top.lowerBound, y: 0), control1: CGPoint(x: bottom.lowerBound, y: middle), control2: CGPoint(x: top.lowerBound, y: middle))
        }
    }
}

// MARK: - one-character-counts

/// Um desenho da tela e as quatro contagens dele, alinhadas: cada code point em cima das unidades e dos bytes que o formam.
private struct OneCharacterCountsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sample = 2
    @State private var column = 1

    private static let samples = ["\u{e7}", "c\u{327}", "😀", "👍🏽", "🇧🇷", "👨‍👩‍👧"]

    var body: some View {
        let counts = CharacterCounts(Self.samples[sample])
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(Self.samples.indices, id: \.self) { i in
                    Button {
                        sample = i
                        column = min(1, CharacterCounts(Self.samples[i]).units.count - 1)
                    } label: {
                        // Os dois ç têm o mesmo desenho: o segundo mostra os dois code points dele.
                        Text(i == 1 ? "c + ¸" : Self.samples[i])
                            .font(.system(size: (i == 1 ? 15 : 19) * scale.figureScale))
                            .fixedSize()
                            .frame(width: (i == 1 ? 50 : 38) * scale.figureScale, height: 34 * scale.figureScale)
                            .background(i == sample ? FigureInk.verb.opacity(0.22) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(i == sample ? FigureInk.verb : Theme.hairline))
                    }
                    .buttonStyle(.plain)
                    .help(i == 1 ? lang.t("c with a combining cedilla", "c com cedilha combinante") : "")
                    .accessibilityLabel(i == 1 ? lang.t("c with a combining cedilla", "c com cedilha combinante") : Self.samples[i])
                    .accessibilityAddTraits(i == sample ? .isSelected : [])
                }
            }
            Measured { width in rows(counts, width: width) }
            HStack(spacing: 8) {
                Button { column -= 1 } label: { Label(lang.t("Cursor to the left", "Cursor à esquerda"), systemImage: "arrow.left") }.disabled(column == 0)
                Button { column += 1 } label: { Label(lang.t("Cursor to the right", "Cursor à direita"), systemImage: "arrow.right") }.disabled(column == counts.units.count - 1)
                FigureNote(lang.t("cursor on unit **\(column)**", "cursor na unidade **\(column)**")).monospacedDigit()
            }
            .labelStyle(.iconOnly)
            .controlSize(.small)
            FigureNote(note(counts), reserving: [longest], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: sample)
        .motionSafeAnimation(.snappy, value: column)
    }

    private func rows(_ counts: CharacterCounts, width: CGFloat) -> some View {
        let s = scale.figureScale, unit = min(width / CGFloat(counts.bytes), 46 * s), total = max(unit * CGFloat(counts.bytes), 46 * s)
        let sizes = counts.points.map { $0.utf8.count }
        let hex = { (value: UInt32, digits: Int) in String(repeating: "0", count: max(digits - String(value, radix: 16).count, 0)) + String(value, radix: 16) }
        return VStack(spacing: 9) {
            row(lang.t("grapheme", "grafema"), lang.t("graphemes", "grafemas"), counts.graphemes) {
                cell(width: total, tint: nil, lit: false, height: 52) { Text(counts.text).font(.system(size: 32 * s)) }
            }
            row("code point", "code points", counts.points.count) {
                HStack(spacing: 0) {
                    ForEach(counts.points.indices, id: \.self) { i in
                        cell(width: unit * CGFloat(sizes[i]), tint: pieceTints[i % pieceTints.count], lit: false) {
                            // A largura curta não cabe o `U+` e os números numa linha só.
                            Text(verbatim: "U+" + hex(counts.points[i].value, 4).uppercased()).font(font(11)).minimumScaleFactor(0.8).lineLimit(1)
                        }
                    }
                }
            }
            row(lang.t("UTF-16 unit, what the course counts", "unidade do UTF-16, o que o curso conta"), lang.t("UTF-16 units, what the course counts", "unidades do UTF-16, o que o curso conta"), counts.units.count, strong: true) {
                HStack(spacing: 0) {
                    ForEach(counts.units.indices, id: \.self) { i in
                        let owner = counts.owners[i]
                        cell(width: unit * CGFloat(sizes[owner]) / CGFloat(counts.owners.count { $0 == owner }), tint: pieceTints[owner % pieceTints.count], lit: i == column) {
                            Text(verbatim: hex(UInt32(counts.units[i]), 4)).font(font(11, bold: i == column)).fixedSize()
                        }
                        .onTapGesture { column = i }
                    }
                }
            }
            row("byte", "bytes", counts.bytes) {
                HStack(spacing: 0) {
                    ForEach(Array(counts.points.enumerated().flatMap { point in point.element.utf8.map { (point.offset, $0) } }.enumerated()), id: \.offset) { _, item in
                        cell(width: unit, tint: pieceTints[item.0 % pieceTints.count], lit: false) {
                            Text(verbatim: hex(UInt32(item.1), 2)).font(font(11)).fixedSize()
                        }
                    }
                }
            }
        }
    }

    private func font(_ size: CGFloat, bold: Bool = false) -> Font {
        .system(size: size * scale.figureScale, weight: bold ? .bold : .regular, design: .monospaced)
    }

    private func row(_ one: String, _ many: String, _ count: Int, strong: Bool = false, @ViewBuilder cells: () -> some View) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Tag("\(count)", color: strong ? FigureInk.verb : Theme.text, size: 13, weight: .bold)
                Tag(count == 1 ? one : many, color: strong ? FigureInk.verb : Theme.secondary, size: 11.5)
            }
            cells()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) \(count == 1 ? one : many)")
    }

    private func cell(width: CGFloat, tint: Color?, lit: Bool, height: CGFloat = 28, @ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return content()
            .foregroundStyle(Theme.text)
            .frame(width: max(width - 2, 1), height: height * scale.figureScale)
            .background(lit ? FigureInk.verb.opacity(0.36) : tint?.opacity(0.17) ?? Theme.fill, in: shape)
            .overlay(shape.strokeBorder(lit ? FigureInk.verb : tint?.opacity(0.5) ?? Theme.hairline, lineWidth: lit ? 2 : 1))
            .padding(.horizontal, 1)
            .contentShape(.rect)
    }

    private func note(_ counts: CharacterCounts) -> String {
        guard counts.units.count > 1 else {
            return lang.t("One unit, one stop: here the cursor of the course and the eye agree.", "Uma unidade, uma parada: aqui o cursor do curso e o olho concordam.")
        }
        let left = counts.afterDeleting(column)
        let place = column == 0
            ? lang.t("The cursor is at the start of the drawing.", "O cursor está no começo do desenho.")
            : lang.t("The cursor is in the middle of the drawing.", "O cursor está no meio do desenho.")
        return place + " " + lang.t("An `x` here deletes one of the \(counts.units.count) units and leaves **\(left)**.", "Um `x` aqui apaga uma das \(counts.units.count) unidades e deixa **\(left)**.")
    }

    private var longest: String {
        lang.t("The cursor is in the middle of the drawing. An `x` here deletes one of the 8 units and leaves **👨‍👩‍👧👧**.", "O cursor está no meio do desenho. Um `x` aqui apaga uma das 8 unidades e deixa **👨‍👩‍👧👧**.")
    }
}
