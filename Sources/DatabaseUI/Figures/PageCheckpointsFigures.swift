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

    var body: some View {
        switch self {
        case .varint: VarintFigure()
        case .record: RecordFigure()
        case .header: PageHeaderFigure()
        case .cells: CellKindsFigure()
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

    nonisolated static let varintExamples = [127, 128, 300, 16_383, 16_384, (1 << 53) - 1]

    /// O registro de `[7, 'ana', null, 2.5]`: o tipo serial de cada valor e os bytes dele no corpo.
    static let recordTypes = [0x01, 0x13, 0x00, 0x07]
    static let recordBodies = [[0x07], [0x61, 0x6E, 0x61], [], [0x40, 0x04, 0, 0, 0, 0, 0, 0]]

    /// O cabeçalho de uma página interna de tabela com 3 células de 5 bytes e a página 9 à direita.
    static let interiorHeader = [[0x05], [0, 0], [0, 3], [0x0F, 0xF1], [0], [0, 0, 0, 9]]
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

/// O que se escreveu no campo da varint, lido como o TypeScript leria: `1e3` é 1000, e `1.5` é um número
/// que o `putVarint` recusa.
nonisolated enum VarintInput: Equatable {
    case number(Int)
    case refused(String)
    case notANumber

    init(_ text: String) {
        let typed = text.trimmingCharacters(in: .whitespaces)
        let largest = PageCheckpointsFigures.varintExamples.last!
        guard typed.wholeMatch(of: /[-+]?(\d+([.,]\d*)?|[.,]\d+)([eE][-+]?\d+)?/) != nil,
              let value = Double(typed.replacing(",", with: ".")) else { self = .notANumber; return }
        // Acima de 2^53 o Double arredonda, mas ali qualquer número já é recusado.
        guard value >= 0, value <= Double(largest), value == value.rounded() else { self = .refused(typed); return }
        self = .number(Int(value))
    }

    var number: Int? { if case .number(let number) = self { number } else { nil } }
}

/// Um número cortado em grupos de 7 bits, um byte por linha, com o bit alto à parte.
private struct VarintFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var typed = "300"
    /// O último número aceito: a tabela dele guarda o lugar enquanto o campo tem um que não serve.
    @State private var value = 300

    private static let largest = PageCheckpointsFigures.varintExamples.last!

    var body: some View {
        let groups = PageCheckpointsFigures.varintGroups(value), bytes = PageCheckpointsFigures.varintBytes(value)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                TextField(lang.t("Number", "Número"), text: Binding(get: { text }, set: { typed = $0 }))
                    .accessibilityLabel(lang.t("Number", "Número"))
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 190 * scale.figureScale)
                FlowLayout(spacing: 5) {
                    ForEach(PageCheckpointsFigures.varintExamples, id: \.self) { example in
                        Button(example == Self.largest ? "2^53 − 1" : lang.number(example)) { typed = "\(example)" }
                            .disabled(example == VarintInput(text).number)
                    }
                }
                .controlSize(.small)
            }
            ZStack {
                ViewThatFits(in: .horizontal) {
                    table(groups, bytes, side: 19)
                    table(groups, bytes, side: 15.5)
                }
                .opacity(refusal == nil ? 1 : 0)
                .accessibilityHidden(refusal != nil)
                if let refusal { FigureVerdict(kind: .bad, text: refusal).frame(maxWidth: 360 * scale.figureScale) }
            }
            FigureNote(note(groups, bytes), reserving: [note([1, 0, 0], [129, 128, 0])], lines: .center)
                .opacity(refusal == nil ? 1 : 0)
                .accessibilityHidden(refusal != nil)
        }
        .onChange(of: typed) { if let number = VarintInput(text).number { value = number } }
        .animation(.smooth(duration: 0.25), value: bytes.count)
    }

    private var text: String { photographed.map { ["300", "300", "-1", "abc"][min($0, 3)] } ?? typed }

    private var refusal: String? {
        switch VarintInput(text) {
        case .number: nil
        case .refused(let typed): lang.t("`putVarint` refuses \(typed): it is not an integer from 0 to 2^53 − 1.", "O `putVarint` recusa \(typed): não é um inteiro de 0 a 2^53 − 1.")
        case .notANumber: lang.t("This is not a number. `putVarint` takes an integer from 0 to 2^53 − 1.", "Isto não é um número. O `putVarint` recebe um inteiro de 0 a 2^53 − 1.")
        }
    }

    private func table(_ groups: [Int], _ bytes: [Int], side: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                FigureNote(lang.t("more?", "mais?"), color: TokenPalette.op).fixedSize().frame(width: 40 * scale.figureScale, alignment: .leading)
                FigureNote(lang.t("7 bits of the number", "7 bits do número")).fixedSize()
            }
            ForEach(bytes.indices, id: \.self) { byte($0, group: groups[$0], byte: bytes[$0], last: $0 == bytes.count - 1, side: side) }
        }
    }

    private func byte(_ index: Int, group: Int, byte: Int, last: Bool, side: CGFloat) -> some View {
        HStack(spacing: 2) {
            ByteSlot(text: last ? "0" : "1", tint: last ? Theme.tertiary : TokenPalette.op, side: side)
                .frame(width: 40 * scale.figureScale, alignment: .leading)
            ForEach(0..<7, id: \.self) { ByteSlot(text: "\(group >> (6 - $0) & 1)", tint: TokenPalette.identifier, side: side) }
            FigureTitle(ByteMath.hex(byte), mono: true).fixedSize().padding(.leading, 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Byte \(index + 1): group \(group), \(last ? "the last one" : "another follows"), ", "Byte \(index + 1): grupo \(group), \(last ? "o último" : "vem outro"), ") + "0x" + ByteMath.hex(byte))
    }

    private func note(_ groups: [Int], _ bytes: [Int]) -> String {
        let count = lang.many(bytes.count, "byte", "bytes", "byte", "bytes")
        guard groups.count > 1 else { return lang.t("**\(count)**: the number fits in 7 bits.", "**\(count)**: o número cabe em 7 bits.") }
        guard groups.count < 4 else { return lang.t("**\(count)**: \(groups.count) groups of 7 bits, the one worth the most first.", "**\(count)**: \(groups.count) grupos de 7 bits, o que vale mais primeiro.") }
        let sum = groups.enumerated().map { i, group in
            let power = 1 << (7 * (groups.count - 1 - i))
            return power == 1 ? "\(group)" : "\(group) × \(lang.number(power))"
        }
        return "**\(count)**: \(sum.joined(separator: " + "))."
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
