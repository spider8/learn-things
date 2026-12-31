import LearnCore
import LearnUI
import SwiftUI
import TCPCore

enum BitsFigures: String, FigureGroup {
    case byte = "byte-bits"
    case operation = "bit-operation"
    case number = "number-bytes"

    var body: some View {
        switch self {
        case .byte: ByteBitsFigure()
        case .operation: BitOperationFigure()
        case .number: NumberBytesFigure()
        }
    }
}

private func hex(_ byte: UInt8) -> String { String(format: "%02x", byte) }

/// Eight bits side by side. With `flip`, each one is a button.
private struct BitRow: View {
    @Environment(\.textScale) private var scale
    let byte: UInt8
    let tint: Color
    /// What is written above each bit.
    var heads: [String] = []
    /// Bits with a strong outline.
    var marked: UInt8 = 0
    var name: (Int) -> String = { "bit \(128 >> $0)" }
    var flip: ((UInt8) -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<8, id: \.self) { i in
                VStack(spacing: 3) {
                    if !heads.isEmpty {
                        Text(verbatim: heads[i])
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                            .accessibilityHidden(true)
                    }
                    cell(i)
                }
                .padding(.trailing, i == 3 ? 8 : 0)
            }
        }
    }

    @ViewBuilder private func cell(_ i: Int) -> some View {
        let bit = UInt8(128) >> UInt8(i), on = byte & bit != 0
        if let flip {
            Button { flip(bit) } label: { face(on, bit) }
                .buttonStyle(.plain)
                .accessibilityLabel(name(i))
                .accessibilityValue(on ? "1" : "0")
        } else {
            face(on, bit).accessibilityHidden(true)
        }
    }

    private func face(_ on: Bool, _ bit: UInt8) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous), strong = marked & bit != 0
        return Text(verbatim: on ? "1" : "0")
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(on ? Theme.text : Theme.secondary)
            .frame(width: 27 * scale.figureScale, height: 32 * scale.figureScale)
            .background(on ? tint.opacity(0.28) : Theme.fill, in: shape)
            .overlay(shape.strokeBorder(strong ? TokenPalette.number : on ? tint.opacity(0.7) : Theme.hairline, lineWidth: strong ? 2 : 1))
            .contentShape(.rect)
    }
}

private struct ByteBitsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var byte: UInt8 = 0x45

    var body: some View {
        VStack(spacing: 14) {
            BitRow(byte: byte, tint: TokenPalette.identifier, heads: (0..<8).map { "\(128 >> $0)" }, flip: { byte ^= $0 })
            FigureReadout(entries: [
                .init(lang.t("Number", "Número"), "\(byte)"),
                .init(lang.t("High half", "Metade alta"), String(byte >> 4, radix: 16), TokenPalette.type),
                .init(lang.t("Low half", "Metade baixa"), String(byte & 15, radix: 16), TokenPalette.string),
                .init(lang.t("Hexadecimal", "Hexadecimal"), hex(byte)),
            ])
            FigureNote(note, reserving: [longest], lines: .center).frame(maxWidth: 520)
        }
    }

    private var note: String { Self.note(byte, lang) }
    private var longest: String { Self.note(0x7F, lang) }

    private static func note(_ byte: UInt8, _ lang: AppLanguage) -> String {
        let version = Int(byte >> 4), words = Int(byte & 15)
        let size = lang.many(words, "word", "words", "palavra", "palavras") + ", " + lang.many(words * 4, "byte", "bytes", "byte", "bytes")
        let read = lang.t("As the first byte of a packet: version \(version), header of \(size).", "Como primeiro byte de um pacote: versão \(version), cabeçalho de \(size).")
        let verdict = version != 4
            ? lang.t("It is not IPv4, and the packet is thrown away.", "Não é IPv4, e o pacote é jogado fora.")
            : words < 5 ? lang.t("The IPv4 header has at least 5 words, so the packet is thrown away.", "O cabeçalho IPv4 tem no mínimo 5 palavras, então o pacote é jogado fora.")
            : words == 5 ? lang.t("It is what almost every packet brings.", "É o que quase todo pacote traz.")
            : lang.t("There are options after the 20 fixed bytes.", "Há opções depois dos 20 bytes fixos.")
        return read + " " + verdict
    }
}

private struct BitOperationFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var byte: UInt8 = 0x10
    @State private var mask: UInt8 = 0x02
    @State private var operation = BitOperation.on

    private var result: UInt8 { operation(byte, mask) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Operação"), selection: $operation, options: [
                (.on, lang.t("Turn on", "Ligar")), (.off, lang.t("Turn off", "Desligar")), (.flip, lang.t("Flip", "Virar")), (.look, lang.t("Look", "Olhar")),
            ])
            VStack(alignment: .leading, spacing: 10) {
                row("byte", byte) {
                    BitRow(byte: byte, tint: LayerInk.tcp, heads: TCPFlags.names, name: { "byte, " + TCPFlags.names[$0] }, flip: { byte ^= $0 })
                }
                row(lang.t("mask", "máscara"), mask) {
                    BitRow(byte: mask, tint: TokenPalette.number, name: { lang.t("mask, ", "máscara, ") + TCPFlags.names[$0] }, flip: { mask ^= $0 })
                }
                row(operation.code.replacing("mask", with: lang.t("mask", "máscara")), result) {
                    BitRow(byte: result, tint: LayerInk.tcp, marked: result ^ byte)
                }
            }
            .fixedSize()
            FigureNote(note, reserving: [longest], lines: .center).frame(maxWidth: 520)
        }
    }

    private func row(_ name: String, _ value: UInt8, @ViewBuilder bits: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                FigureTitle(name, mono: true)
                Spacer(minLength: 12)
                FigureTitle("0x" + hex(value), color: Theme.secondary, mono: true)
            }
            bits()
        }
    }

    private var note: String {
        let changed = TCPFlags.on(result ^ byte), left = TCPFlags.on(result)
        let moved = changed.isEmpty ? lang.t("No bit changed.", "Nenhum bit mudou.")
            : lang.t("Changed: \(changed.joined(separator: ", ")).", "Mudou: \(changed.joined(separator: ", ")).")
        return moved + " " + (left.isEmpty ? lang.t("In the result, no flag is on.", "No resultado, nenhuma flag está ligada.")
            : lang.t("On in the result: \(left.joined(separator: ", ")).", "Ligadas no resultado: \(left.joined(separator: ", "))."))
    }

    private var longest: String {
        let all = TCPFlags.names.joined(separator: ", ")
        return lang.t("Changed: \(all). On in the result: \(all).", "Mudou: \(all). Ligadas no resultado: \(all).")
    }
}

private struct NumberBytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var value = 50_000.0

    private var number: SplitNumber { SplitNumber(Int(value)) }

    var body: some View {
        VStack(spacing: 14) {
            FigureDial(label: lang.t("number", "número"), value: $value, range: 0...65535, step: 1, text: lang.number(number.value))
            HStack(spacing: 8) {
                ForEach([80, 443, 1500, 50_000], id: \.self) { n in
                    Button(lang.number(n)) { value = Double(n) }
                }
            }
            .figureControls()
            FigureNote("\(number.high) × 256 + \(number.low) = \(lang.number(number.value))", color: Theme.text, lines: .center)
            TileGrid(minimum: 170) {
                order(lang.t("Network: high byte first", "Rede: byte alto primeiro"), highFirst: true)
                order(lang.t("Card: low byte first", "Placa: byte baixo primeiro"), highFirst: false)
            }
            .frame(maxWidth: 480 * scale.figureScale)
            FigureNote(note, reserving: [lang.t("Written in one order and read in the other, it becomes **65,535**.", "Escrito numa ordem e lido na outra, vira **65.535**.")], lines: .center)
        }
    }

    private func order(_ title: String, highFirst: Bool) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(title)
                HStack(spacing: 6) {
                    byte(isHigh: highFirst)
                    byte(isHigh: !highFirst)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func byte(isHigh: Bool) -> some View {
        let tint = isHigh ? TokenPalette.number : TokenPalette.type
        return Text(verbatim: hex(UInt8(isHigh ? number.high : number.low)))
            .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .frame(width: 40 * scale.figureScale, height: 34 * scale.figureScale)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
    }

    private var note: String {
        number.swapped == number.value
            ? lang.t("The two bytes are the same, and the order makes no difference.", "Os dois bytes são iguais, e a ordem não faz diferença.")
            : lang.t("Written in one order and read in the other, it becomes **\(lang.number(number.swapped))**.",
                     "Escrito numa ordem e lido na outra, vira **\(lang.number(number.swapped))**.")
    }
}
