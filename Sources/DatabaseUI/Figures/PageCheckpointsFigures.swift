import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PageCheckpointsFigures: String, FigureGroup {
    case varint = "varint-split"
    case record = "record-annotated"
    case header = "page-header-bytes"
    case cells = "cell-by-page-kind"
    case trunk = "freelist-trunk-page"

    var body: some View {
        switch self {
        case .varint: VarintFigure()
        case .record: RecordFigure()
        case .header: PageHeaderFigure()
        case .cells: CellKindsFigure()
        case .trunk: TrunkFigure()
        }
    }

    /// Os grupos de 7 bits de um número, o que vale mais primeiro.
    static func varintGroups(_ value: Int) -> [Int] {
        var groups = [value % 128], rest = value / 128
        while rest > 0 {
            groups.insert(rest % 128, at: 0)
            rest /= 128
        }
        return groups
    }

    static func varintBytes(_ value: Int) -> [Int] {
        let groups = varintGroups(value)
        return groups.enumerated().map { $0 < groups.count - 1 ? $1 + 128 : $1 }
    }

    static let varintExamples = [127, 300, 16_384]

    /// O registro de `[7, 'ana', null, 2.5]`: o tipo serial de cada valor e os bytes dele no corpo.
    static let recordTypes = [0x01, 0x13, 0x00, 0x07]
    static let recordBodies = [[0x07], [0x61, 0x6E, 0x61], [], [0x40, 0x04, 0, 0, 0, 0, 0, 0]]

    /// O cabeçalho de uma página interna de tabela com 3 células de 5 bytes e a página 9 à direita.
    static let interiorHeader = [[0x05], [0, 0], [0, 3], [0x0F, 0xF1], [0], [0, 0, 0, 9]]

    /// O tronco 5 depois de `free(5)`, `free(12)`, `free(7)` e `free(20)`: próximo, contagem e folhas.
    static let trunkNumbers = [0, 3, 12, 7, 20]
}

/// Uma casa de memória com um texto: um bit, um byte em hexadecimal ou um número.
struct ByteSlot: View {
    @Environment(\.textScale) private var scale
    let text: String
    let tint: Color
    var side: CGFloat = 24
    var empty = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(max(side * 0.48, 11), scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.text)
            .fixedSize()
            .frame(width: side * scale.figureScale, height: 25 * scale.figureScale)
            .background(tint.opacity(empty ? 0 : 0.2), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: empty ? [3, 3] : [])))
    }
}

/// O 300 cortado em grupos de 7 bits, com o bit alto de cada byte à parte.
private struct VarintFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var value = 300

    var body: some View {
        let groups = PageCheckpointsFigures.varintGroups(value)
        let bytes = PageCheckpointsFigures.varintBytes(value)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Number", "Número"), selection: $value,
                         options: PageCheckpointsFigures.varintExamples.map { ($0, lang.number($0)) })
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        FigureTitle(lang.number(value), mono: true)
                        FigureArrow()
                        HStack(spacing: 2) {
                            ForEach(bytes.indices, id: \.self) { ByteSlot(text: ByteMath.hex(bytes[$0]), tint: TokenPalette.identifier, side: 28) }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(lang.number(value)): \(bytes.map(ByteMath.hex).joined(separator: " "))")
                    FigureNote(groups.count == 1 ? lang.t("7 bits are enough: a single group", "Bastam 7 bits: um grupo só")
                        : "\(lang.number(value)) = \(sum(groups))")
                }
                ForEach(groups.indices, id: \.self) { i in
                    byte(i, group: groups[i], byte: bytes[i], last: i == groups.count - 1)
                }
            }
        }
    }

    private func sum(_ groups: [Int]) -> String {
        groups.enumerated().map { i, group in
            let power = (0..<(groups.count - 1 - i)).reduce(1) { product, _ in product * 128 }
            return power == 1 ? "\(group)" : "\(group) × \(lang.number(power))"
        }.joined(separator: " + ")
    }

    private func byte(_ index: Int, group: Int, byte: Int, last: Bool) -> some View {
        let bits = (0..<7).map { group >> (6 - $0) & 1 }
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("Byte \(index + 1): group \(group)", "Byte \(index + 1): grupo \(group)"))
            HStack(spacing: 2) {
                ByteSlot(text: last ? "0" : "1", tint: last ? Theme.tertiary : TokenPalette.op, side: 19).padding(.trailing, 6)
                ForEach(bits.indices, id: \.self) { ByteSlot(text: "\(bits[$0])", tint: TokenPalette.identifier, side: 19) }
            }
            FigureNote(last ? lang.t("High bit off: the last byte.", "Bit alto desligado: o último byte.")
                : lang.t("High bit on: another byte follows.", "Bit alto ligado: vem outro byte."),
                color: last ? Theme.secondary : TokenPalette.op)
            FigureNote(last ? "\(byte) = `0x\(ByteMath.hex(byte))`" : "\(group) + 128 = \(byte) = `0x\(ByteMath.hex(byte))`", color: Theme.text)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Os 17 bytes de um registro na ordem do arquivo; embaixo, o que cada valor tem no cabeçalho e no corpo.
private struct RecordFigure: View {
    @Environment(\.appLanguage) private var lang
    private let types = PageCheckpointsFigures.recordTypes
    private let bodies = PageCheckpointsFigures.recordBodies
    private let names = ["7", "'ana'", "NULL", "2.5"]
    private let tints = [TokenPalette.identifier, TokenPalette.string, TokenPalette.keyword, TokenPalette.type]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            part(lang.t("Header: 5 bytes", "Cabeçalho: 5 bytes")) {
                ByteSlot(text: ByteMath.hex(types.count + 1), tint: PagePalette.header)
                ForEach(types.indices, id: \.self) { ByteSlot(text: ByteMath.hex(types[$0]), tint: tints[$0]) }
            }
            part(lang.t("Body: 12 bytes", "Corpo: 12 bytes")) {
                ForEach(bodies.indices, id: \.self) { i in
                    ForEach(bodies[i].indices, id: \.self) { ByteSlot(text: ByteMath.hex(bodies[i][$0]), tint: tints[i]) }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                line(lang.t("Size", "Tamanho"), tint: PagePalette.header, bytes: "`05`",
                     lang.t("5 bytes in the header, this one included", "5 bytes no cabeçalho, contando este"))
                ForEach(types.indices, id: \.self) { i in
                    line(names[i], tint: tints[i], bytes: link(i), rules[i])
                }
            }
        }
    }

    private var rules: [String] {
        [
            lang.t("type 1: a 1-byte integer", "tipo 1: um inteiro de 1 byte"),
            lang.t("type 13 + 2 × 3 = 19: a text of 3 bytes, in UTF-8", "tipo 13 + 2 × 3 = 19: um texto de 3 bytes, em UTF-8"),
            lang.t("type 0: nothing in the body", "tipo 0: nada no corpo"),
            lang.t("type 7: a float64, 8 bytes", "tipo 7: um float64, 8 bytes"),
        ]
    }

    private func link(_ i: Int) -> String {
        let body = bodies[i].map(ByteMath.hex).joined(separator: " ")
        return "`\(ByteMath.hex(types[i]))`" + (body.isEmpty ? "" : " → `\(body)`")
    }

    private func part(_ title: String, @ViewBuilder cells: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle(title)
            FlowLayout(spacing: 2) { cells() }
        }
        .accessibilityElement(children: .combine)
    }

    private func line(_ name: String, tint: Color, bytes: String, _ rule: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                FigureTitle(name, color: tint, mono: true)
                FigureNote(bytes, color: Theme.text)
                FigureNote(rule)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// Os seis campos do cabeçalho de uma página, um por linha, com uma casa por byte.
private struct PageHeaderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let bytes = PageCheckpointsFigures.interiorHeader

    var body: some View {
        // As seis linhas saem do mesmo jeito: o nome só vai ao lado das casas se couber em todas.
        let word = FlexColumns.longestWord(names.map(\.0).joined(separator: " "), font: .boldSystemFont(ofSize: 13 * min(scale, 1.6)))
        VStack(alignment: .leading, spacing: 12) {
            FigureNote(lang.t("Example: an interior page of a table, with 3 cells", "Exemplo: uma página interna de tabela, com 3 células"))
            ViewThatFits(in: .horizontal) {
                Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 11) {
                    ForEach(bytes.indices, id: \.self) { i in
                        GridRow {
                            slots(i)
                            text(i).frame(minWidth: word, idealWidth: max(word, 100), maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(bytes.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 4) {
                            slots(i)
                            text(i)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func slots(_ i: Int) -> some View {
        HStack(spacing: 2) {
            Text("+\(bytes[..<i].joined().count)")
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .fixedSize()
                .frame(width: 26 * scale.figureScale, alignment: .leading)
            ForEach(bytes[i].indices, id: \.self) {
                ByteSlot(text: ByteMath.hex(bytes[i][$0]), tint: i == bytes.count - 1 ? PagePalette.color(.tableInterior) : PagePalette.header)
            }
        }
    }

    private func text(_ i: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            FigureTitle(names[i].0)
            FigureNote(names[i].1)
        }
    }

    private var names: [(String, String)] {
        [
            (lang.t("kind of page", "tipo da página"), lang.t("5: table interior", "5: interna de tabela")),
            (lang.t("first freeblock", "primeiro bloco livre"), lang.t("0 in this course", "0 neste curso")),
            (lang.t("number of cells", "número de células"), "3"),
            (lang.t("start of the cell area", "começo da área das células"), lang.t("byte 4,081", "byte 4.081")),
            (lang.t("fragmented bytes", "bytes fragmentados"), lang.t("0 in this course", "0 neste curso")),
            (lang.t("right child", "filho da direita"), lang.t("page 9; only on interior pages", "página 9; só nas páginas internas")),
        ]
    }
}

/// Os campos de uma célula em cada tipo de página, na ordem em que são gravados.
private struct CellKindsFigure: View {
    @Environment(\.appLanguage) private var lang

    private enum Part: Hashable { case child, size, rowid, key, payload }
    private let formats: [(kind: PageKind, parts: [Part])] = [
        (.tableLeaf, [.size, .rowid, .payload]),
        (.tableInterior, [.child, .key]),
        (.indexLeaf, [.size, .payload]),
        (.indexInterior, [.child, .size, .payload]),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(formats, id: \.kind) { format in
                VStack(alignment: .leading, spacing: 5) {
                    FigureTitle("\(format.kind.name(lang)) (\(format.kind.rawValue))", color: PagePalette.color(format.kind))
                    FlowLayout(spacing: 3) {
                        ForEach(format.parts, id: \.self) { PartBox(title: title($0), size: size($0), tint: tint($0)) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func title(_ part: Part) -> String {
        switch part {
        case .child: lang.t("left child", "filho da esquerda")
        case .size: lang.t("payload size", "tamanho do payload")
        case .rowid: "rowid"
        case .key: lang.t("key", "chave")
        case .payload: "payload"
        }
    }

    private func size(_ part: Part) -> String {
        switch part {
        case .child: "4 bytes"
        case .size: "varint: N"
        case .rowid, .key: "varint"
        case .payload: "N bytes"
        }
    }

    private func tint(_ part: Part) -> Color {
        switch part {
        case .child: TokenPalette.keyword
        case .size: TokenPalette.number
        case .rowid, .key: TokenPalette.op
        case .payload: TokenPalette.identifier
        }
    }
}

private struct PartBox: View {
    let title: String
    let size: String
    let tint: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 1) {
            FigureTitle(title)
            FigureNote(size)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(tint.opacity(0.16), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.55)))
    }
}

/// Uma página tronco como a lista de números de 4 bytes que ela é.
private struct TrunkFigure: View {
    @Environment(\.appLanguage) private var lang
    private let numbers = PageCheckpointsFigures.trunkNumbers

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            FigureNote(lang.t("Example: trunk 5, with three free pages in it. Each box is a 4-byte number.",
                              "Exemplo: o tronco 5, com três páginas livres nele. Cada casa é um número de 4 bytes."))
            part(lang.t("bytes 0 to 3", "bytes 0 a 3"), lang.t("the next trunk (0: none)", "o próximo tronco (0: nenhum)")) {
                ByteSlot(text: "\(numbers[0])", tint: TokenPalette.keyword, side: 26)
            }
            part(lang.t("bytes 4 to 7", "bytes 4 a 7"), lang.t("how many leaves this one has", "quantas folhas este tem")) {
                ByteSlot(text: "\(numbers[1])", tint: PagePalette.header, side: 26)
            }
            part(lang.t("byte 8 on", "byte 8 em diante"), lang.t("the leaf numbers, up to 1,016", "os números das folhas, até 1.016")) {
                ForEach(numbers.dropFirst(2), id: \.self) { ByteSlot(text: "\($0)", tint: TokenPalette.identifier, side: 26) }
                ForEach(0..<2, id: \.self) { _ in ByteSlot(text: "", tint: TokenPalette.identifier, side: 26, empty: true) }
                ByteSlot(text: "…", tint: .clear, side: 20)
            }
            part(lang.t("bytes 4,072 to 4,095", "bytes 4.072 a 4.095"), lang.t("the last 6 slots, which SQLite never uses", "os 6 últimos lugares, que o SQLite nunca usa")) {
                ForEach(0..<6, id: \.self) { _ in ByteSlot(text: "", tint: Theme.tertiary, side: 26, empty: true) }
            }
        }
    }

    private func part(_ range: String, _ name: String, @ViewBuilder cells: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            FigureNote(range)
            FlowLayout(spacing: 2) { cells() }
            FigureTitle(name)
        }
        .accessibilityElement(children: .combine)
    }
}
