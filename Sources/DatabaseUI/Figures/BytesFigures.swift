import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum BytesFigures: String, FigureGroup {
    case bits = "byte-bits"
    case masks = "bit-masks"
    case arithmetic = "bit-arithmetic"
    case endian = "byte-order"
    case signed = "twos-complement"
    case text = "text-bytes"

    var body: some View {
        switch self {
        case .bits: ByteBitsFigure()
        case .masks: MasksFigure()
        case .arithmetic: ArithmeticFigure()
        case .endian: ByteOrderFigure()
        case .signed: SignedFigure()
        case .text: TextBytesFigure()
        }
    }
}

/// The sums the figures show, checked against the engine in `BytesFigureTests`.
enum ByteMath {
    /// `value` in `size` bytes, most significant first; a negative one comes out in two's complement.
    static func bigEndian(_ value: Int, size: Int) -> [UInt8] {
        (0..<size).reversed().map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    static func hex(_ byte: some BinaryInteger) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16) }

    // JavaScript's operators, which cut the number to 32 bits before the operation.
    static func and127(_ x: Int) -> Int { Int(Int32(truncatingIfNeeded: x) & 127) }
    static func shiftRight7(_ x: Int) -> Int { Int(UInt32(truncatingIfNeeded: x) >> 7) }
    static func shiftLeft7(_ x: Int, or group: Int32) -> Int { Int(Int32(truncatingIfNeeded: x) << 7 | group) }
}

/// A mask or shift operation on a byte, done the way JavaScript does it.
nonisolated enum MaskOperation: String, CaseIterable, Sendable {
    case low = "& 127", high = "& 128", set = "| 128", right = ">>> 7", double = "<< 1"

    func result(_ byte: UInt8) -> Int {
        let x = Int(byte)
        return switch self {
        case .low: x & 127
        case .high: x & 128
        case .set: x | 128
        case .right: x >> 7
        case .double: x << 1
        }
    }

    var mask: UInt8? {
        switch self {
        case .low: 127
        case .high, .set: 128
        case .right, .double: nil
        }
    }
}

/// A character in UTF-8: the bits of the code point, split among the bytes after the prefix of each one.
nonisolated struct EncodedCharacter: Sendable {
    let scalar: Unicode.Scalar
    var bytes: [UInt8] { Array(String(scalar).utf8) }

    /// The bits of each byte that tell its role, not the character.
    func prefix(_ index: Int) -> Int { index > 0 ? 2 : bytes.count == 1 ? 1 : bytes.count + 1 }

    static let samples = ["a", "é", "日", "😀"].map { EncodedCharacter(scalar: $0.unicodeScalars.first!) }
}

/// A bit: filled when on, outline only when off.
private struct BitCell: View {
    @Environment(\.textScale) private var scale
    let on: Bool
    let tint: Color
    var side: CGFloat = 20

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(on ? "1" : "0")
            .font(Theme.scaled(max(side * 0.5, 11), scale: scale, maxFactor: 1.4, weight: on ? .bold : .regular, design: .monospaced))
            .foregroundStyle(on ? Theme.text : Theme.secondary)
            .frame(width: side * scale.figureScale, height: side * 1.15 * scale.figureScale)
            .background(tint.opacity(on ? 0.3 : 0), in: shape)
            .overlay(shape.strokeBorder(on ? tint.opacity(0.7) : Theme.hairline))
            .contentShape(shape)
    }
}

private extension UInt8 {
    func has(_ bit: Int) -> Bool { self >> bit & 1 == 1 }
}

/// The weight of each bit; a click turns it on or off, and the sum follows.
private struct ByteBitsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var byte: UInt8 = 0b1010_1100

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                bits(side: 48)
                bits(side: 32)
                bits(side: 22)
            }
            FigureNote(sum(byte), color: Theme.text, reserving: [sum(255)], lines: .center).monospacedDigit()
            FigureNote(lang.t("Click a bit to turn it on or off.", "Clique num bit para ligar ou desligar."))
        }
    }

    private func bits(side: CGFloat) -> some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 5) {
            row("bit") { number("\($0)", color: Theme.secondary) }
            row(nil) { bit in
                let weight = 1 << bit
                Button { byte ^= UInt8(weight) } label: { BitCell(on: byte.has(bit), tint: accent, side: side) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("bit \(bit), worth \(weight)", "bit \(bit), vale \(weight)"))
                    .accessibilityValue(byte.has(bit) ? lang.t("on", "ligado") : lang.t("off", "desligado"))
            }
            row(lang.t("worth", "vale")) { number("\(1 << $0)", color: byte.has($0) ? accent : Theme.secondary, strong: byte.has($0)) }
        }
    }

    private func row(_ label: String?, @ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        GridRow {
            FigureNote(label ?? "").fixedSize().gridColumnAlignment(.leading).padding(.trailing, 4)
            ForEach((4..<8).reversed(), id: \.self) { cell($0) }
            Color.clear.frame(width: 2, height: 1)
            ForEach((0..<4).reversed(), id: \.self) { cell($0) }
        }
    }

    private func number(_ text: String, color: Color, strong: Bool = false) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: strong ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .accessibilityHidden(true)
    }

    private func sum(_ byte: UInt8) -> String {
        let weights = (0..<8).reversed().filter { byte.has($0) }.map { "\(1 << $0)" }
        return weights.count > 1 ? weights.joined(separator: " + ") + " = **\(byte)**" : "**\(byte)**"
    }
}

/// A byte the learner builds, the mask below it and the result, column by column.
private struct MasksFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var byte: UInt8 = 172
    @State private var operation = MaskOperation.low

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Conta"), selection: $operation, options: MaskOperation.allCases.map { ($0, "x \($0.rawValue)") })
            ViewThatFits(in: .horizontal) {
                sum(side: 38)
                sum(side: 27)
                sum(side: 21)
            }
            LiveCode(["\(byte) \(operation.rawValue)  // \(operation.result(byte))"], reserving: [["255 >>> 7  // 510"]])
            FigureNote(note(operation), reserving: MaskOperation.allCases.map(note), lines: .center).frame(maxWidth: 520)
        }
        .animation(.smooth(duration: 0.2), value: operation)
    }

    private func sum(side: CGFloat) -> some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 5) {
            row("x", "\(byte)", accent) { bit in
                Button { byte ^= 1 << bit } label: { BitCell(on: byte.has(bit), tint: accent, side: side) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("bit \(bit)")
                    .accessibilityValue(byte.has(bit) ? lang.t("on", "ligado") : lang.t("off", "desligado"))
            }
            if let mask = operation.mask {
                row(String(operation.rawValue.prefix(1)), "\(mask)", TokenPalette.number) { BitCell(on: mask.has($0), tint: TokenPalette.number, side: side) }
            } else {
                GridRow {
                    FigureTitle(String(operation.rawValue.prefix { $0 != " " }), color: Theme.secondary, mono: true).fixedSize().padding(.trailing, 4)
                    FigureNote(operation == .right ? lang.t("each bit 7 places to the right", "cada bit 7 casas à direita") : lang.t("each bit 1 place to the left", "cada bit 1 casa à esquerda"), color: TokenPalette.number)
                        .frame(height: side * 1.15 * scale.figureScale)
                        .gridCellColumns(10)
                }
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            row("=", "\(operation.result(byte))", accent) { bit in
                let on = operation.result(byte) >> bit & 1 == 1
                // The strong outline marks a bit the operation changed.
                BitCell(on: on, tint: accent, side: side)
                    .overlay { if on != byte.has(bit) { RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(Theme.warn, lineWidth: 2) } }
            }
        }
    }

    private func row(_ sign: String, _ value: String, _ tint: Color, @ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        GridRow {
            FigureTitle(sign, color: Theme.secondary, mono: true).padding(.trailing, 4)
            ForEach((4..<8).reversed(), id: \.self) { cell($0) }
            Color.clear.frame(width: 3, height: 1)
            ForEach((0..<4).reversed(), id: \.self) { cell($0) }
            FigureTitle(value, color: tint, mono: true)
                .fixedSize()
                .frame(minWidth: 26 * scale.figureScale, alignment: .trailing)
                .padding(.leading, 5)
        }
    }

    private func note(_ operation: MaskOperation) -> String {
        switch operation {
        case .low: lang.t("The mask has a 0 only in the high bit: it **clears** that one and keeps the other 7.", "A máscara só tem 0 no bit alto: ela **apaga** esse e guarda os outros 7.")
        case .high: lang.t("Only the high bit gets through. The result is 0 when it is off, and 128 when it is on.", "Só o bit alto passa. O resultado é 0 quando ele está desligado, e 128 quando está ligado.")
        case .set: lang.t("The high bit comes out **on** whatever it was, and the others stay as they are.", "O bit alto sai **ligado**, esteja como estiver, e os outros ficam como estão.")
        case .right: lang.t("The 7 low bits fall off, and the high one lands in place 0.", "Os 7 bits de baixo caem, e o alto vai parar na casa 0.")
        case .double: lang.t("Each bit moves up one place, so the number doubles. The high bit goes to place 8, outside these eight.", "Cada bit sobe uma casa, e o número dobra. O bit alto vai para a casa 8, fora destas oito.")
        }
    }
}

/// The code point's bits on top and, below, the same bits in the file's bytes.
private struct TextBytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var index = 1
    private let tints = [TokenPalette.identifier, TokenPalette.string, TokenPalette.keyword, TokenPalette.number]

    var body: some View {
        let character = EncodedCharacter.samples[index]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Character", "Caractere"), selection: $index, options: EncodedCharacter.samples.enumerated().map { ($0, String($1.scalar)) })
            ZStack(alignment: .top) {
                // The figure starts out at the height of the four-byte character.
                drawing(EncodedCharacter.samples.last!).hidden().accessibilityHidden(true)
                drawing(character)
            }
            FlowLayout(spacing: 8) {
                ValueChip(name: "'\(character.scalar)'.length", value: "\(String(character.scalar).utf16.count)", tint: Theme.secondary)
                ValueChip(name: lang.t("bytes in the file", "bytes no arquivo"), value: "\(character.bytes.count)", tint: TokenPalette.identifier)
            }
        }
    }

    private func drawing(_ character: EncodedCharacter) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                FigureTitle("code point \(lang.number(Int(character.scalar.value))) = 0x\(String(character.scalar.value, radix: 16))")
                FlowLayout(spacing: 7) {
                    ForEach(character.bytes.indices, id: \.self) { i in
                        HStack(spacing: 1.5) { ForEach(character.prefix(i)..<8, id: \.self) { bit(character.bytes[i], $0, tints[i]) } }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                ForEach(character.bytes.indices, id: \.self) { i in
                    HStack(spacing: 1.5) {
                        ForEach(0..<8, id: \.self) { place in
                            bit(character.bytes[i], place, place < character.prefix(i) ? nil : tints[i])
                                .padding(.trailing, place == character.prefix(i) - 1 ? 5 : 0)
                        }
                        FigureTitle(ByteMath.hex(character.bytes[i]), color: tints[i], mono: true).fixedSize().padding(.leading, 8)
                        FigureNote(role(i, of: character.bytes.count)).padding(.leading, 5)
                    }
                }
                // The bytes this character doesn't use, so the figure always has the height of four.
                ForEach(character.bytes.count..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(Theme.tertiary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .frame(width: (15 * 8) * scale.figureScale + 7 * 1.5 + 5, height: 21 * scale.figureScale)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(character.scalar): code point \(character.scalar.value), " + character.bytes.map(ByteMath.hex).joined(separator: " "))
    }

    /// The bit at position `place`, counted from the left; with no color, it belongs to the byte's prefix.
    private func bit(_ byte: UInt8, _ place: Int, _ tint: Color?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return Text(byte.has(7 - place) ? "1" : "0")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: tint == nil ? .regular : .semibold, design: .monospaced))
            .foregroundStyle(tint == nil ? Theme.secondary : Theme.text)
            .frame(width: 15 * scale.figureScale, height: 21 * scale.figureScale)
            .background((tint ?? .clear).opacity(0.24), in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(tint == nil ? 0.4 : 0.6)))
    }

    private func role(_ index: Int, of count: Int) -> String {
        if index > 0 { return lang.t("continues", "continua") }
        return count == 1 ? lang.t("alone", "sozinho") : lang.t("first of \(count)", "primeiro de \(count)")
    }
}

/// The arithmetic that works for any size next to the 32-bit operator, with a number that fits and
/// one that doesn't.
private struct ArithmeticFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var x = big
    private static let big = (1 << 40) + 5
    private let group = 5

    var body: some View {
        let name = lang.t("group", "grupo")
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                FigureTitle("x =", mono: true)
                FigurePicker(label: "x", selection: $x, options: [(300, "300"), (Self.big, "2 ** 40 + 5")])
                FigureTitle("\(name) = \(group)", mono: true)
            }
            TileGrid(minimum: 215) {
                tile(lang.t("The low 7 bits", "Os 7 bits de baixo"),
                     "x % 128", x % 128, "x & 127", ByteMath.and127(x))
                tile(lang.t("The bits above them, 7 places right", "Os bits de cima, 7 casas à direita"),
                     "Math.floor(x / 128)", x / 128, "x >>> 7", ByteMath.shiftRight7(x))
                tile(lang.t("Open 7 places for the group", "Abrir 7 casas para o grupo"),
                     "x * 128 + \(name)", x * 128 + group, "(x << 7) | \(name)", ByteMath.shiftLeft7(x, or: Int32(group)))
            }
        }
    }

    private func tile(_ title: String, _ sum: String, _ right: Int, _ bits: String, _ cut: Int) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FigureTitle(title)
                result(sum, right, correct: true)
                Divider()
                result(bits, cut, correct: cut == right)
            }
        }
    }

    private func result(_ code: String, _ value: Int, correct: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            FigureNote("`\(code)`")
            HStack(spacing: 6) {
                Image(systemName: correct ? "checkmark" : "xmark").accessibilityRemoveTraits(.isSelected)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.6, weight: .semibold))
                    .foregroundStyle(correct ? Theme.pass : Theme.fail)
                    .accessibilityLabel(correct ? lang.t("right", "certo") : lang.t("wrong", "errado"))
                FigureTitle(lang.number(value), color: correct ? Theme.text : Theme.fail, mono: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The same number in both orders; each byte carries its weight, and the strong color marks the
/// most significant one.
private struct ByteOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent

    var body: some View {
        TileGrid(minimum: 340) {
            tile(4096, size: 2)
            tile(70000, size: 4)
        }
    }

    private func tile(_ value: Int, size: Int) -> some View {
        let bytes = Array(ByteMath.bigEndian(value, size: size).enumerated())
        return FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureTitle(lang.t("\(lang.number(value)) in \(size) bytes", "\(lang.number(value)) em \(size) bytes"))
                order("big-endian", bytes, size: size)
                order("little-endian", bytes.reversed(), size: size)
            }
        }
    }

    private func order(_ name: String, _ bytes: [(offset: Int, element: UInt8)], size: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureNote(name)
            FlowLayout(spacing: 5) {
                ForEach(bytes, id: \.offset) { index, byte in
                    cell(byte, weight: 1 << (8 * (size - 1 - index)), strength: 0.5 * pow(0.5, Double(index)))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): " + bytes.map { ByteMath.hex($0.element) }.joined(separator: " "))
    }

    private func cell(_ byte: UInt8, weight: Int, strength: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(spacing: 3) {
            Text(ByteMath.hex(byte))
                .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: 74 * scale.figureScale, height: 30 * scale.figureScale)
                .background(accent.opacity(strength), in: shape)
                .overlay(shape.strokeBorder(accent.opacity(0.5)))
            Text("× \(lang.number(weight))")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .fixedSize()
        }
    }
}

/// The 256 values of a signed byte on a ruler, and four numbers on their way to the file.
private struct SignedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    private let negative = TokenPalette.number

    private var examples: [(value: Int, size: Int, note: String)] {
        [(127, 1, lang.t("the largest in 1 byte", "o maior de 1 byte")),
         (-1, 1, lang.t("in 1 byte", "em 1 byte")),
         (-128, 1, lang.t("the smallest in 1 byte", "o menor de 1 byte")),
         (-300, 2, lang.t("in 2 bytes", "em 2 bytes"))]
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 4) {
                half(0, 127, lang.t("High bit off", "Bit alto desligado"), accent)
                half(-128, -1, lang.t("High bit on", "Bit alto ligado"), negative)
            }
            ViewThatFits(in: .horizontal) {
                table(wide: true)
                table(wide: false)
            }
        }
    }

    private func half(_ first: Int, _ last: Int, _ title: String, _ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            FigureNote(title, color: tint)
            ends(hex(first, 1), hex(last, 1), Theme.text)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(tint.opacity(0.22), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(0.55)))
            ends("\(first)", "\(last)", tint).padding(.horizontal, 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(title): bytes \(hex(first, 1)) to \(hex(last, 1)) are \(first) to \(last)",
                                   "\(title): os bytes \(hex(first, 1)) a \(hex(last, 1)) são \(first) a \(last)"))
    }

    private func ends(_ first: String, _ last: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            FigureTitle(first, color: color, mono: true).fixedSize()
            Rectangle().fill(Theme.tertiary.opacity(0.5)).frame(height: 1)
            FigureTitle(last, color: color, mono: true).fixedSize()
        }
    }

    private func table(wide: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: wide ? 18 : 10, verticalSpacing: 9) {
            ForEach(examples, id: \.value) { example in
                let tint = example.value < 0 ? negative : accent
                GridRow {
                    FigureTitle("\(example.value)", color: tint, mono: true).fixedSize().gridColumnAlignment(.trailing)
                    VStack(alignment: .leading, spacing: 1) {
                        FigureNote(sum(example.value, example.size), color: Theme.text).monospacedDigit()
                        if !wide { FigureNote(example.note) }
                    }
                    .fixedSize()
                    FigureArrow()
                    HStack(spacing: 2) {
                        ForEach(Array(ByteMath.bigEndian(example.value, size: example.size).enumerated()), id: \.offset) { _, byte in
                            ByteSlot(text: ByteMath.hex(byte), tint: tint, side: 28)
                        }
                    }
                    if wide { FigureNote(example.note).fixedSize() }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func sum(_ value: Int, _ size: Int) -> String {
        guard value < 0 else { return lang.t("stays \(value)", "fica \(value)") }
        let range = 1 << (8 * size)
        return "\(value) + \(lang.number(range)) = \(lang.number(value + range))"
    }

    private func hex(_ value: Int, _ size: Int) -> String {
        ByteMath.bigEndian(value, size: size).map(ByteMath.hex).joined(separator: " ")
    }
}
