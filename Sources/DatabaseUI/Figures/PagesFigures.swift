import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PagesFigures: String, FigureGroup {
    case courseParts = "course-parts"
    case fileHeader = "file-header"
    case serialTypes = "serial-types"

    var body: some View {
        switch self {
        case .courseParts: CoursePartsFigure()
        case .fileHeader: FileHeaderFigure()
        case .serialTypes: SerialTypesFigure()
        }
    }
}

/// As cinco partes com as peças de cada uma, juntas pelas promessas que cumprem.
private struct CoursePartsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            groups(wide: true)
            groups(wide: false)
        }
    }

    private func groups(wide: Bool) -> some View {
        VStack(spacing: 10) {
            tile(lang.t("What was saved stays saved, and finding one row does not mean reading all of them",
                        "O que foi salvo continua salvo, e achar uma linha não é ler todas"), [.file, .tree], wide)
            tile(lang.t("The file answers SQL", "O arquivo responde a SQL"), [.query], wide)
            tile(lang.t("A change happens entirely or not at all, and two programs can use the file at once",
                        "Uma mudança acontece inteira ou não acontece, e dois programas podem usar o arquivo ao mesmo tempo"), [.crash, .closer], wide)
        }
    }

    private func tile(_ promise: String, _ parts: [DatabasePart], _ wide: Bool) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureNote(promise)
                ForEach(parts, id: \.self) { part in
                    HStack(alignment: .top, spacing: 10) {
                        StageNumber(number: DatabasePart.allCases.firstIndex(of: part)! + 1)
                        if wide {
                            FigureTitle(part.title(lang)).padding(.top, 4).frame(width: 150 * scale.figureScale, alignment: .leading)
                            chain(pieces(part))
                        } else {
                            VStack(alignment: .leading, spacing: 7) {
                                FigureTitle(part.title(lang)).padding(.top, 4)
                                chain(pieces(part))
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func chain(_ names: [String]) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(names.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    FigureNote(names[i], color: Theme.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.selection, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    if i < names.count - 1 { FigureArrow() }
                }
            }
        }
    }

    private func pieces(_ part: DatabasePart) -> [String] {
        switch part {
        case .file: ["varint", lang.t("record", "registro"), lang.t("page", "página"), "pager"]
        case .tree: ["cursor", lang.t("insert", "inserir"), lang.t("delete", "remover"), lang.t("index", "índice")]
        case .query: [lang.t("catalog", "catálogo"), lang.t("operators", "operadores"), lang.t("join", "junção"), "planner"]
        case .crash: ["WAL", lang.t("recovery", "recuperação"), "checkpoint", "snapshot"]
        case .closer: [lang.t("affinity", "afinidade"), "ALTER TABLE", lang.t("shared index", "índice compartilhado")]
        }
    }
}

/// Linhas em que se clica: números à esquerda, o texto no meio, o valor à direita.
private struct PickTable: View {
    @Environment(\.textScale) private var scale
    let header: Row
    let rows: [Row]
    let leading: [CGFloat]
    let trailing: CGFloat
    @Binding var selection: Int

    struct Row {
        let numbers: [String]
        let text: String
        let value: String
    }

    var body: some View {
        VStack(spacing: 0) {
            line(header, title: true)
            ForEach(rows.indices, id: \.self) { i in
                Button { selection = i } label: {
                    line(rows[i])
                        .background(i == selection ? TokenPalette.identifier.opacity(0.16) : .clear,
                                    in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(i == selection ? .isSelected : [])
            }
        }
    }

    private func line(_ row: Row, title: Bool = false) -> some View {
        let s = scale.figureScale
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            ForEach(row.numbers.indices, id: \.self) { i in
                text(row.numbers[i], title: title).frame(width: leading[i] * s, alignment: .leading)
            }
            Group {
                if title { FigureTitle(row.text, color: Theme.secondary) } else { FigureNote(row.text, color: Theme.text) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            text(row.value, title: title).frame(width: trailing * s, alignment: .trailing).multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
    }

    @ViewBuilder private func text(_ text: String, title: Bool) -> some View {
        if title {
            FigureTitle(text, color: Theme.secondary)
        } else {
            Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.text)
        }
    }
}

/// Os 100 primeiros bytes de um arquivo que as peças gravaram: 600 clientes, menos 299 apagados.
struct FileHeaderSample {
    static let bytes: [UInt8] = Array("SQLite format 3\0".utf8) + [
        0x10, 0x00, 0x01, 0x01, 0x00, 0x40, 0x20, 0x20, 0, 0, 0, 3, 0, 0, 0, 9,
        0, 0, 0, 3, 0, 0, 0, 3, 0, 0, 0, 1, 0, 0, 0, 4,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0,
    ] + [UInt8](repeating: 0, count: 28) + [0, 0, 0, 3, 0x00, 0x2E, 0x99, 0xB0]

    /// O texto inicial e os sete números de que a leitura fala.
    static let fields = [0..<16, 16..<18, 24..<28, 28..<32, 32..<36, 36..<40, 40..<44, 56..<60]

    static func number(_ field: Range<Int>) -> Int { bytes[field].reduce(0) { $0 * 256 + Int($1) } }
}

/// Os bytes do cabeçalho como um editor hexadecimal os mostra; o campo escolhido acende nos dois lados.
private struct FileHeaderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var selected = 1

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    map(columns: 16)
                    table.frame(minWidth: 350, idealWidth: 350, maxWidth: .infinity)
                }
                VStack(spacing: 14) {
                    map(columns: 16)
                    table.frame(idealWidth: 300)
                }
                VStack(spacing: 14) {
                    map(columns: 8)
                    table.frame(idealWidth: 200)
                }
            }
            FigureNote(lang.t("The bytes without a box belong to other fields of the header.", "Os bytes sem caixa são de outros campos do cabeçalho."))
        }
    }

    private var table: some View {
        PickTable(
            header: .init(numbers: [lang.t("Offset", "Posição"), "Bytes"], text: lang.t("What", "O quê"), value: lang.t("Here", "Aqui")),
            rows: zip(FileHeaderSample.fields, names).enumerated().map { i, field in
                .init(numbers: ["\(field.0.lowerBound)", "\(field.0.count)"], text: field.1, value: i == 0 ? "" : "\(FileHeaderSample.number(field.0))")
            },
            leading: [58, 40], trailing: 38, selection: $selected
        )
    }

    private var names: [String] {
        [
            lang.t("the text `SQLite format 3` and a zero byte", "o texto `SQLite format 3` e um byte zero"),
            lang.t("page size", "tamanho da página"),
            lang.t("change counter: grows on every write", "contador de mudanças: cresce a cada escrita"),
            lang.t("how many pages the file has", "quantas páginas o arquivo tem"),
            lang.t("first page of the free list (part 1, pager)", "primeira página da lista de livres (parte 1, pager)"),
            lang.t("how many pages are free", "quantas páginas estão livres"),
            lang.t("schema cookie: grows on every change to the schema", "schema cookie: cresce a cada mudança no esquema"),
            lang.t("text encoding: 1 is UTF-8", "codificação do texto: 1 é UTF-8"),
        ]
    }

    private func map(columns: Int) -> some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(stride(from: 0, to: FileHeaderSample.bytes.count, by: columns)), id: \.self) { start in
                HStack(spacing: 0) {
                    Text("\(start)")
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.tertiary)
                        .frame(width: 18 * s, alignment: .trailing)
                        .padding(.trailing, 5)
                    ForEach(start..<min(start + columns, FileHeaderSample.bytes.count), id: \.self) { byte($0) }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The 100 bytes in hexadecimal", "Os 100 bytes em hexadecimal"))
        .accessibilityValue(FileHeaderSample.bytes[FileHeaderSample.fields[selected]].map(ByteMath.hex).joined(separator: " "))
    }

    @ViewBuilder private func byte(_ index: Int) -> some View {
        let field = FileHeaderSample.fields.firstIndex { $0.contains(index) }
        let lit = field == selected
        let cell = Text(ByteMath.hex(FileHeaderSample.bytes[index]))
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: lit ? .bold : .regular, design: .monospaced))
            .foregroundStyle(field == nil ? Theme.tertiary : Theme.text)
            .frame(width: 20 * scale.figureScale, height: 22 * scale.figureScale)
        if let field {
            let range = FileHeaderSample.fields[field]
            let first: CGFloat = index == range.lowerBound ? 1 : 0, last: CGFloat = index == range.upperBound - 1 ? 1 : 0
            let shape = UnevenRoundedRectangle(topLeadingRadius: 5 * first, bottomLeadingRadius: 5 * first, bottomTrailingRadius: 5 * last, topTrailingRadius: 5 * last)
            Button { selected = field } label: {
                cell
                    .background { shape.fill(lit ? TokenPalette.identifier.opacity(0.3) : Theme.selection).padding(.leading, first).padding(.trailing, last) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            cell
        }
    }
}

/// A célula da linha `(NULL, 300, 2.5, 1, 'Caio')`, de rowid 1, com um exemplo de cada tipo serial.
struct SerialSample {
    static let columns: [(name: String, value: String, type: UInt8, bytes: [UInt8])] = [
        ("note", "NULL", 0, []),
        ("points", "300", 2, [0x01, 0x2C]),
        ("balance", "2.5", 7, [0x40, 0x04, 0, 0, 0, 0, 0, 0]),
        ("active", "1", 9, []),
        ("name", "'Caio'", 21, Array("Caio".utf8)),
    ]
    static let rowid: UInt8 = 1
    static let headerSize = UInt8(columns.count + 1)
    static let recordSize = headerSize + UInt8(columns.reduce(0) { $0 + $1.bytes.count })
    static let cell = [recordSize, rowid, headerSize] + columns.map(\.type) + columns.flatMap(\.bytes)
}

/// A tabela dos tipos e, embaixo, uma linha de verdade: o tipo de cada coluna e os bytes do valor dela.
private struct SerialTypesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var selected = 1

    var body: some View {
        VStack(spacing: 16) {
            PickTable(
                header: .init(numbers: [lang.t("Type", "Tipo")], text: lang.t("Value", "Valor"), value: lang.t("Example", "Exemplo")),
                rows: zip(types, SerialSample.columns).map { .init(numbers: [$0.0], text: $0.1, value: $1.value) },
                leading: [64], trailing: 62, selection: $selected
            )
            VStack(alignment: .leading, spacing: 16) {
                strip(lang.t("Cell: record size (\(SerialSample.recordSize) bytes) and rowid", "Célula: tamanho do registro (\(SerialSample.recordSize) bytes) e rowid"), [
                    ByteField([ByteMath.hex(SerialSample.recordSize)], name: lang.t("size", "tamanho")),
                    ByteField([ByteMath.hex(SerialSample.rowid)], name: "rowid"),
                ])
                strip(lang.t("Record header: its size and one type per column", "Cabeçalho do registro: o tamanho dele e um tipo por coluna"),
                      [ByteField([ByteMath.hex(SerialSample.headerSize)], name: lang.t("size", "tamanho"))]
                          + SerialSample.columns.indices.map { field($0, [SerialSample.columns[$0].type], PagePalette.header) })
                strip(lang.t("Values, one after the other", "Valores, um atrás do outro"),
                      SerialSample.columns.indices.filter { !SerialSample.columns[$0].bytes.isEmpty }
                          .map { field($0, SerialSample.columns[$0].bytes, PagePalette.cells) })
            }
            FigureNote(notes[selected], reserving: notes, lines: .center)
        }
    }

    private func strip(_ title: String, _ fields: [ByteField]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureTitle(title, color: Theme.secondary)
            ByteStrip(fields)
        }
    }

    private func field(_ column: Int, _ bytes: [UInt8], _ tint: Color) -> ByteField {
        ByteField(bytes.map(ByteMath.hex), name: SerialSample.columns[column].name, tint: column == selected ? tint : nil)
    }

    private var types: [(String, String)] {
        [
            ("0", "NULL"),
            ("1–6", lang.t("an integer in 1, 2, 3, 4, 6 or 8 bytes", "um inteiro em 1, 2, 3, 4, 6 ou 8 bytes")),
            ("7", lang.t("a floating-point number, 8 bytes", "um número de ponto flutuante, 8 bytes")),
            ("8, 9", lang.t("the integers 0 and 1, in no bytes at all", "os inteiros 0 e 1, sem byte nenhum")),
            ("13, 15 …", lang.t("a text in UTF-8: type n has (n\u{A0}−\u{A0}13)\u{A0}/\u{A0}2 bytes", "um texto em UTF-8: o tipo n tem (n\u{A0}−\u{A0}13)\u{A0}/\u{A0}2 bytes")),
        ]
    }

    private var notes: [String] {
        [
            lang.t("`note` has type 0: it is NULL, and there is no byte for it among the values.",
                   "`note` tem o tipo 0: é NULL, e não há byte para ela entre os valores."),
            lang.t("`points` has type 2, an integer in 2 bytes: `01 2c` = 1 × 256 + 44 = 300.",
                   "`points` tem o tipo 2, um inteiro em 2 bytes: `01 2c` = 1 × 256 + 44 = 300."),
            lang.t("`balance` has type 7: its 8 bytes among the values are 2.5 in floating point.",
                   "`balance` tem o tipo 7: os 8 bytes dela entre os valores são 2.5 em ponto flutuante."),
            lang.t("`active` has type 9, which already says the value is 1. There is no byte for it among the values.",
                   "`active` tem o tipo 9, que já diz que o valor é 1. Não há byte para ela entre os valores."),
            lang.t("`name` has type `0x15`, which is 21: a text of (21 − 13) / 2 = 4 bytes.",
                   "`name` tem o tipo `0x15`, que é 21: um texto de (21 − 13) / 2 = 4 bytes."),
        ]
    }
}
