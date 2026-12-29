import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 1: o arquivo, o contrato do buffer e o array de linhas. As outras estruturas moram em
// BufferFigures.swift.

/// Cada caractere de um arquivo sobre o byte dele; o escolhido mostra a conta do hexadecimal.
struct BytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// O byte escolhido, contado do começo do arquivo.
    @State private var selected = 0

    private static let lines = ["um\n", "ação\n"]
    /// Cada byte com o caractere de que ele faz parte e o lugar dele ali dentro.
    private static let bytes: [(byte: UInt8, char: Character, place: Int, count: Int)] = lines.joined().flatMap { char in
        let bytes = Array(String(char).utf8)
        return bytes.enumerated().map { ($0.element, char, $0.offset, bytes.count) }
    }

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                ForEach(Self.lines.indices, id: \.self) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(lang.t("Line \(row)", "Linha \(row)"))
                        HStack(spacing: 4) {
                            ForEach(characters(row), id: \.start) { item in column(item.char, from: item.start, count: item.count) }
                        }
                    }
                }
            }
            FigureNote(note, reserving: [longest], lines: .center).monospacedDigit()
        }
    }

    private func characters(_ row: Int) -> [(char: Character, start: Int, count: Int)] {
        var start = Self.lines[..<row].reduce(0) { $0 + $1.utf8.count }
        return Self.lines[row].map { char in
            let count = String(char).utf8.count
            defer { start += count }
            return (char, start, count)
        }
    }

    /// O caractere em cima, da largura dos bytes que ele ocupa.
    private func column(_ char: Character, from start: Int, count: Int) -> some View {
        let s = scale.figureScale, side = 34 * s
        let chosen = (start..<start + count).contains(selected), tint = char == "\n" ? FigureInk.verb : FigureInk.motion
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(spacing: 4) {
            Tag(visibleGlyph(char), color: chosen ? tint : Theme.text, size: 17, weight: .medium, mono: true)
                .frame(width: side * CGFloat(count), height: side * 1.1)
                .background(tint.opacity(chosen ? 0.24 : 0.13), in: shape)
                .overlay(shape.strokeBorder(chosen ? tint.opacity(0.8) : Theme.hairline))
                .contentShape(.rect)
                .onTapGesture { selected = start }
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                ForEach(start..<start + count, id: \.self) { i in
                    let on = i == selected
                    Button { selected = i } label: {
                        Tag(hex(Self.bytes[i].byte), color: on ? tint : Theme.secondary, size: 13, weight: on ? .bold : .regular, mono: true)
                            .frame(width: side, height: 24 * s)
                            .background(tint.opacity(on ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(visibleGlyph(char)), \(hex(Self.bytes[i].byte))")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private var note: String {
        let item = Self.bytes[selected], byte = Int(item.byte)
        let what = item.char == "\n" ? lang.t("the newline", "a quebra de linha")
            : item.count == 1 ? lang.t("the code of `\(item.char)`", "o código do `\(item.char)`")
            : item.place == 0 ? lang.t("the first of the two bytes of `\(item.char)`", "o primeiro dos dois bytes do `\(item.char)`")
            : lang.t("the second of the two bytes of `\(item.char)`", "o segundo dos dois bytes do `\(item.char)`")
        return "`\(hex(item.byte))` = \(byte / 16) × 16 + \(byte % 16) = **\(byte)**, \(what)"
    }

    private var longest: String {
        "`c3` = 12 × 16 + 3 = **195**, " + lang.t("the second of the two bytes of `ã`", "o primeiro dos dois bytes do `ã`")
    }

    private func hex(_ byte: UInt8) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16) }
}

/// Três arquivos e o que `openText` faz de cada um.
struct OpenTextFigure: View {
    @Environment(\.appLanguage) private var lang
    private let files = [("um\ndois\n", "um\ndois", true), ("um\ndois", "um\ndois", false), ("", "", false)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    LabelText(lang.t("File", "Arquivo"))
                    Color.clear.frame(width: 1, height: 1)
                    LabelText(lang.t("Text in the buffer", "Texto no buffer"))
                    LabelText("finalNewline", tracking: 0)
                }
                ForEach(files.indices, id: \.self) { i in
                    GridRow {
                        strip(files[i].0, last: files[i].2)
                        FigureArrow()
                        strip(files[i].1)
                        flag(files[i].2)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(files.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 6) {
                        strip(files[i].0, last: files[i].2)
                        HStack(spacing: 8) {
                            FigureArrow(symbol: "arrow.turn.down.right")
                            strip(files[i].1)
                            flag(files[i].2)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func strip(_ text: String, last: Bool = false) -> some View {
        if text.isEmpty {
            FigureNote(lang.t("empty", "vazio")).padding(.vertical, 4)
        } else {
            GlyphStrip(text: text) { last && $0 == text.count - 1 ? FigureInk.verb : nil }
        }
    }

    private func flag(_ on: Bool) -> some View {
        Pill(text: on ? "true" : "false", color: on ? FigureInk.verb : Theme.secondary, symbol: on ? "checkmark" : "minus")
    }
}

/// As quatro perguntas que todo buffer responde, cada uma feita ao mesmo texto.
struct BufferContractFigure: View {
    @Environment(\.appLanguage) private var lang
    private let text = "um dois"

    var body: some View {
        TileGrid(minimum: 290) {
            tile("length", lang.t("how many characters the text has", "quantos caracteres o texto tem")) {
                GlyphStrip(text: text)
                result("7")
            }
            tile("slice(3, 7)", lang.t("the text between two positions", "o texto entre duas posições")) {
                GlyphStrip(text: text) { $0 >= 3 ? FigureInk.motion : nil }
                result("'dois'")
            }
            tile("insert(2, ' e')", lang.t("puts text at a position", "põe texto numa posição")) {
                GlyphStrip(text: "um e dois") { (2..<4).contains($0) ? FigureInk.added : nil }
                result("'um e dois'")
            }
            tile("delete(0, 3)", lang.t("removes the text between two positions", "tira o texto entre duas posições")) {
                GlyphStrip(text: text) { $0 < 3 ? Theme.fail : nil }
                result("'dois'")
            }
        }
    }

    private func tile(_ call: String, _ note: String, @ViewBuilder demo: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(call, mono: true)
                FigureNote(note)
                VStack(alignment: .leading, spacing: 6) { demo() }.padding(.top, 2)
            }
        }
    }

    private func result(_ value: String) -> some View {
        HStack(spacing: 6) {
            FigureArrow()
            FigureTitle(value, mono: true)
        }
    }
}

/// O array de linhas: o que muda ao digitar uma letra e ao quebrar uma linha.
struct LineArrayFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var moment = Moment.text

    private enum Moment: Hashable { case text, letter, split }
    private enum Change { case none, copied, moved }

    private var rows: [(id: Int, text: String, change: Change)] {
        switch moment {
        case .text: [(0, "um", .none), (1, "dois", .none), (2, "tres", .none), (3, "quatro", .none)]
        case .letter: [(0, "um", .none), (1, "doois", .copied), (2, "tres", .none), (3, "quatro", .none)]
        case .split: [(0, "um", .none), (1, "do", .copied), (4, "is", .copied), (2, "tres", .moved), (3, "quatro", .moved)]
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Edit", "Edição"), selection: $moment, options: [
                (.text, lang.t("The text", "O texto")),
                (.letter, lang.t("Type a letter", "Digitar uma letra")),
                (.split, lang.t("Split a line", "Quebrar uma linha")),
            ])
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    HStack(spacing: 10) {
                        Text("\(index)")
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 16 * scale.figureScale, alignment: .trailing)
                        GlyphStrip(text: row.text, tint: { _ in color(row.change) }, side: 26)
                        switch row.change {
                        case .none: EmptyView()
                        case .copied: Pill(text: lang.t("new string", "string nova"), color: Theme.warn)
                        case .moved: Pill(text: lang.t("moved down", "desceu uma célula"), color: FigureInk.motion)
                        }
                    }
                }
            }
            .frame(minHeight: 164 * scale.figureScale, alignment: .topLeading)
            FigureNote(note)
        }
        .motionSafeAnimation(.snappy, value: moment)
    }

    private var note: String {
        switch moment {
        case .text: lang.t("Four strings, one per line. The newlines are not stored: they are the gaps between the elements.",
                           "Quatro strings, uma por linha. As quebras não ficam guardadas: são o que separa um elemento do outro.")
        case .letter: lang.t("Only line 1 is copied. The others are not touched.", "Só a linha 1 é copiada. As outras ninguém toca.")
        case .split: lang.t("Two new strings, and every element below moves one place down the array.",
                            "Duas strings novas, e todo elemento de baixo desce uma célula no array.")
        }
    }

    private func color(_ change: Change) -> Color? {
        switch change {
        case .none: nil
        case .copied: Theme.warn
        case .moved: FigureInk.motion
        }
    }
}
