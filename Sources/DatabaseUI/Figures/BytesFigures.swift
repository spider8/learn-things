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

    var body: some View {
        switch self {
        case .bits: ByteBitsFigure()
        case .masks: MasksFigure()
        case .arithmetic: ArithmeticFigure()
        case .endian: ByteOrderFigure()
        case .signed: SignedFigure()
        }
    }
}

/// As contas que as figuras mostram, conferidas contra o motor em `BytesFigureTests`.
enum ByteMath {
    /// `value` em `size` bytes, o que vale mais primeiro; um negativo sai em complemento de dois.
    static func bigEndian(_ value: Int, size: Int) -> [UInt8] {
        (0..<size).reversed().map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    static func hex(_ byte: some BinaryInteger) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16) }

    // Os operadores do JavaScript, que cortam o número para 32 bits antes da conta.
    static func and127(_ x: Int) -> Int { Int(Int32(truncatingIfNeeded: x) & 127) }
    static func shiftRight7(_ x: Int) -> Int { Int(UInt32(truncatingIfNeeded: x) >> 7) }
    static func shiftLeft7(_ x: Int, or group: Int32) -> Int { Int(Int32(truncatingIfNeeded: x) << 7 | group) }
}

/// Uma nota no centro que troca de texto sem mudar a altura da figura: guarda o lugar do maior.
struct CenteredNote: View {
    let text: String
    let color: Color
    let reserving: [String]

    init(_ text: String, color: Color = Theme.secondary, reserving: [String]) {
        self.text = text
        self.color = color
        self.reserving = reserving
    }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(reserving, id: \.self) { FigureNote($0).hidden() }
            FigureNote(text, color: color, lines: .center)
        }
    }
}

/// Um bit: cheio quando está ligado, só o contorno quando está desligado.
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

/// O peso de cada bit; um clique liga ou desliga, e a soma acompanha.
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
            CenteredNote(sum(byte), color: Theme.text, reserving: [sum(255)]).monospacedDigit()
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

/// As quatro contas com máscara, um bit embaixo do outro.
private struct MasksFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 262) {
            MaskTile(a: 172, op: "&", mask: 127, title: lang.t("Clear the high bit", "Apagar o bit alto"))
            MaskTile(a: 44, op: "|", mask: 128, title: lang.t("Set the high bit", "Ligar o bit alto"))
            MaskTile(a: 172, op: "&", mask: 128, title: lang.t("Not zero: the high bit is on", "Não é zero: o bit alto está ligado"))
            MaskTile(a: 44, op: "&", mask: 128, title: lang.t("Zero: the high bit is off", "É zero: o bit alto está desligado"))
        }
    }
}

private struct MaskTile: View {
    @Environment(\.figureAccent) private var accent
    let a: UInt8
    let op: String
    let mask: UInt8
    let title: String

    private var result: UInt8 { op == "&" ? a & mask : a | mask }

    var body: some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FigureTitle(title)
                Grid(horizontalSpacing: 2, verticalSpacing: 4) {
                    row("", a, accent)
                    row(op, mask, TokenPalette.number)
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row("=", result, accent)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(a) \(op) \(mask) = \(result)")
    }

    private func row(_ sign: String, _ byte: UInt8, _ tint: Color) -> some View {
        GridRow {
            FigureTitle(sign, color: Theme.secondary, mono: true).padding(.trailing, 4)
            ForEach((4..<8).reversed(), id: \.self) { BitCell(on: byte.has($0), tint: tint) }
            Color.clear.frame(width: 4, height: 1)
            ForEach((0..<4).reversed(), id: \.self) { BitCell(on: byte.has($0), tint: tint) }
            FigureTitle("\(byte)", color: tint, mono: true)
                .fixedSize()
                .padding(.leading, 6)
                .gridColumnAlignment(.trailing)
        }
    }
}

/// A conta que serve para qualquer tamanho ao lado do operador de 32 bits, com um número que cabe e um
/// que não cabe.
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
                Image(systemName: correct ? "checkmark" : "xmark")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.6, weight: .semibold))
                    .foregroundStyle(correct ? Theme.pass : Theme.fail)
                    .accessibilityLabel(correct ? lang.t("right", "certo") : lang.t("wrong", "errado"))
                FigureTitle(lang.number(value), color: correct ? Theme.text : Theme.fail, mono: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// O mesmo número nas duas ordens; o byte leva o peso dele, e a cor forte é a do que vale mais.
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

/// Os 256 valores de um byte com sinal numa régua, e quatro números a caminho do arquivo.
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
