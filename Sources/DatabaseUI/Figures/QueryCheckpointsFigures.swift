import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum QueryCheckpointsFigures: String, FigureGroup {
    case schemaRows = "catalog-rows"
    case joinRows = "join-rows"
    case operatorPull = "operator-pull"

    var body: some View {
        switch self {
        case .schemaRows: SchemaRowsFigure()
        case .joinRows: JoinRowsFigure()
        case .operatorPull: OperatorPullFigure()
        }
    }
}

struct SchemaRow {
    let type: String
    let name: String
    let table: String
    let root: Int
    let sql: String
    let page: PageKind
    /// O trecho do `sql` que só existe ali: as colunas.
    let columns: String

    static let example = [
        SchemaRow(
            type: "table", name: "person", table: "person", root: 2,
            sql: "CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT) STRICT",
            page: .tableLeaf, columns: "id INTEGER PRIMARY KEY, name TEXT"),
        SchemaRow(
            type: "index", name: "person_name", table: "person", root: 3,
            sql: "CREATE INDEX person_name ON person(name)",
            page: .indexLeaf, columns: "name"),
    ]
}

private struct SchemaRowsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                FigureTitle("sqlite_schema", mono: true)
                FigureNote(lang.t("a table with its root on page 1", "uma tabela com a raiz na página 1"))
            }
            TileGrid {
                ForEach(SchemaRow.example, id: \.name) { SchemaRowTile(row: $0) }
            }
        }
    }
}

private struct SchemaRowTile: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let row: SchemaRow

    var body: some View {
        let tint = PagePalette.color(row.page)
        FigureTile(tint: tint) {
            VStack(alignment: .leading, spacing: 6) {
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
                    field("type") { code("'\(row.type)'") }
                    field("name") { code("'\(row.name)'") }
                    field("tbl_name") { code("'\(row.table)'") }
                    field("rootpage") {
                        HStack(spacing: 6) {
                            code("\(row.root)")
                            FigureArrow()
                            code(lang.t("page \(row.root)", "página \(row.root)"))
                                .foregroundStyle(tint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(tint.opacity(0.7)))
                        }
                        .fixedSize()
                    }
                }
                label("sql")
                Text(sql)
                    .font(font)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var font: Font { Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced) }

    private var sql: AttributedString {
        var text = AttributedString("'\(row.sql)'")
        if let range = text.range(of: row.columns, options: .backwards) {
            text[range].foregroundColor = TokenPalette.number
            text[range].font = font.weight(.semibold)
        }
        return text
    }

    private func field(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        GridRow {
            label(name)
            value()
        }
    }

    private func label(_ name: String) -> some View { code(name).foregroundStyle(Theme.secondary) }

    private func code(_ text: String) -> some View { Text(text).font(font) }
}

enum JoinExample {
    static let outside: [(id: Int, name: String)] = [(1, "ana"), (2, "bia")]
    static let inside: [(id: Int, person: Int, total: Int)] = [(10, 2, 50), (11, 1, 20), (12, 2, 5)]

    /// Cada linha de fora com as de dentro que têm a chave dela, na ordem do laço aninhado.
    static let joined: [[String]] = outside.flatMap { p in
        inside.filter { $0.person == p.id }.map { cells(p) + cells($0) }
    }

    static func cells(_ p: (id: Int, name: String)) -> [String] { ["\(p.id)", "'\(p.name)'"] }
    static func cells(_ o: (id: Int, person: Int, total: Int)) -> [String] { ["\(o.id)", "\(o.person)", "\(o.total)"] }
}

private struct JoinRowsFigure: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    private static let outer = TokenPalette.identifier
    private static let inner = TokenPalette.type

    var body: some View {
        let outside = JoinExample.outside.map(JoinExample.cells), inside = JoinExample.inside.map(JoinExample.cells)
        Grid(horizontalSpacing: 2, verticalSpacing: 3) {
            GridRow {
                FigureTitle(lang.t("p · outside", "p · fora"), color: Self.outer).gridCellColumns(2)
                FigureTitle(lang.t("o · inside", "o · dentro"), color: Self.inner).gridCellColumns(3)
            }
            GridRow {
                ForEach(Array(["id", "name", "id", "person", "total"].enumerated()), id: \.offset) { column, name in
                    Text(name)
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.3, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .padding(.leading, gap(column))
                }
            }
            ForEach(inside.indices, id: \.self) { i in
                row((i < outside.count ? outside[i] : [nil, nil]) + inside[i])
            }
            HStack(spacing: 8) {
                FigureArrow(symbol: "arrow.down")
                FigureTitle("ON p.id = o.person", mono: true)
            }
            .padding(.vertical, 8)
            .gridCellColumns(5)
            ForEach(JoinExample.joined.indices, id: \.self) { row(JoinExample.joined[$0]) }
        }
        .frame(maxWidth: 440)
    }

    private func row(_ values: [String?]) -> some View {
        GridRow {
            ForEach(Array(values.enumerated()), id: \.offset) { column, value in
                if let value {
                    cell(value, tint: column < 2 ? Self.outer : Self.inner, key: column == 0 || column == 3)
                        .padding(.leading, gap(column))
                } else {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// O vão entre os dois lados, igual nas listas e no resultado.
    private func gap(_ column: Int) -> CGFloat { column == 2 ? 8 : 0 }

    /// A chave da junção vai cheia e em negrito; o resto, claro.
    private func cell(_ value: String, tint: Color, key: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(value)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: key ? .bold : .regular, design: .monospaced))
            .foregroundStyle(key ? tint : Theme.text)
            .fixedSize()
            .padding(.horizontal, 2)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(tint.opacity(key ? 0.26 : 0.08), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(key ? 0.8 : 0.25)))
    }
}

/// O `score` das linhas que cada operador entrega, de uma tabela de cinco linhas.
enum PullExample {
    static let scan: [Int?] = [6, nil, 9, 2, 7]
    static let filter = scan.compactMap { $0 }.filter { $0 > 5 }
    static let sort = filter.sorted(by: >)
    static let limit = Array(sort.prefix(2))
}

private struct OperatorPullFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureNote(lang.t("The `score` of each row handed out", "O `score` de cada linha entregue"))
                .padding(.bottom, 3)
            stage("Limit(2)", lang.t("has its two and stops asking", "já tem as duas e para de pedir"), out: PullExample.limit)
            pull
            // O Limit só pede duas: o resto fica guardado no Sort.
            stage("Sort(score DESC)", lang.t("reads all in `open()`; the 6 is never asked for", "lê todas no `open()`; ninguém pede o 6"),
                  out: PullExample.limit, held: Array(PullExample.sort.dropFirst(PullExample.limit.count)))
            pull
            stage("Filter(score > 5)", lang.t("drops NULL and 2", "descarta o NULL e o 2"), out: PullExample.filter)
            pull
            stage("SCAN person", lang.t("reads the table", "lê a tabela"), out: PullExample.scan)
        }
        .frame(maxWidth: 440)
    }

    private func stage(_ name: String, _ note: String, out: [Int?], held: [Int] = []) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 6) {
                FigureTitle(name, mono: true)
                HStack(spacing: 4) {
                    ForEach(out.indices, id: \.self) { ScoreCell(score: out[$0], held: false) }
                    ForEach(held, id: \.self) { ScoreCell(score: $0, held: true) }
                }
                FigureNote(note)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    /// O pedido desce, a linha sobe.
    private var pull: some View {
        HStack(spacing: 22) {
            HStack(spacing: 5) {
                FigureArrow(symbol: "arrow.down")
                FigureNote("`next()`")
            }
            HStack(spacing: 5) {
                FigureArrow(symbol: "arrow.up")
                FigureNote(lang.t("row", "linha"), color: TokenPalette.identifier)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct ScoreCell: View {
    @Environment(\.textScale) private var scale
    let score: Int?
    /// Guardada no operador, sem ter sido entregue.
    let held: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = held ? Theme.tertiary : TokenPalette.identifier
        Text(score.map(String.init) ?? "NULL")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(held ? Theme.secondary : Theme.text)
            .fixedSize()
            .padding(.horizontal, 5)
            .padding(.vertical, 4)
            .frame(minWidth: 26 * scale.figureScale)
            .background(tint.opacity(held ? 0 : 0.18), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: held ? [3, 3] : [])))
    }
}
