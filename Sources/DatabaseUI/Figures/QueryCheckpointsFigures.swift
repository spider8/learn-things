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

/// Uma linha da sqlite_schema.
struct SchemaRow: Equatable {
    let type: String
    let name: String
    let table: String
    let root: Int
    let sql: String

    var page: PageKind { type == "table" ? .tableLeaf : .indexLeaf }
    /// O trecho do `sql` que só existe ali: as colunas.
    var columns: Substring { sql.drop { $0 != "(" }.dropFirst().prefix { $0 != ")" } }

    static let example = [
        SchemaRow(type: "table", name: "person", table: "person", root: 2, sql: "CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT) STRICT"),
        SchemaRow(type: "index", name: "person_name", table: "person", root: 3, sql: "CREATE INDEX person_name ON person(name)"),
    ]
}

private struct SchemaRowsFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 2) {
                FigureTitle("sqlite_schema", mono: true)
                FigureNote(lang.t("a table with its root on page 1", "uma tabela com a raiz na página 1"), lines: .center)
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

/// `Limit(2)` sobre `Sort` sobre `Filter(score > 5)` sobre a varredura, numa tabela de cinco linhas,
/// um pedido por vez: onde está cada linha e quantas vezes cada operador já foi chamado.
nonisolated struct PullRun: Sendable {
    enum Operator: Int, CaseIterable, Sendable { case limit, sort, filter, scan }
    enum Place: Equatable, Sendable { case table, dropped, held, out }

    struct Step: Sendable {
        /// O lugar de cada linha da tabela.
        var places = [Place](repeating: .table, count: scores.count)
        /// Quantas linhas a varredura já entregou.
        var read = 0
        /// As linhas guardadas no `Sort`, pela posição na tabela e na ordem em que ele as tem.
        var held: [Int] = []
        var out: [Int] = []
        /// Quantos `next()` cada operador já recebeu, e quais receberam neste passo.
        var calls = [0, 0, 0, 0]
        var asked: Set<Operator> = []
    }

    static let scores: [Int?] = [6, nil, 9, 2, 7]
    static let count = 2

    /// O começo, cada `next()` que o `Sort` faz no `open()`, e cada `next()` pedido ao `Limit`.
    static let steps: [Step] = {
        var steps = [Step()], step = Step()
        var filling = true
        while filling {
            step.asked = [.filter, .scan]
            step.calls[Operator.filter.rawValue] += 1
            while true {
                step.calls[Operator.scan.rawValue] += 1
                guard step.read < scores.count else { filling = false; break }
                let row = step.read
                step.read += 1
                if let score = scores[row], score > 5 {
                    step.places[row] = .held
                    step.held.append(row)
                    break
                }
                step.places[row] = .dropped
            }
            if !filling { step.held.sort { scores[$0]! > scores[$1]! } }
            steps.append(step)
        }
        for pull in 0...count {
            step.asked = [.limit]
            step.calls[Operator.limit.rawValue] += 1
            if pull < count {
                step.asked.insert(.sort)
                step.calls[Operator.sort.rawValue] += 1
                let row = step.held.removeFirst()
                step.places[row] = .out
                step.out.append(row)
            }
            steps.append(step)
        }
        return steps
    }()
}

private struct OperatorPullFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Namespace private var rows

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2000)) { index in
            let step = PullRun.steps[index]
            VStack(spacing: 0) {
                shelf(step.out, as: .out)
                    .overlay(alignment: .leading) { FigureNote(lang.t("out", "saiu")) }
                link(.limit, step)
                box(.limit, "Limit(2)", step)
                link(.sort, step)
                box(.sort, "Sort(score DESC)", step) { shelf(step.held, as: .held) }
                link(.filter, step)
                box(.filter, "Filter(score > 5)", step) {
                    shelf(PullRun.scores.indices.filter { step.places[$0] == .dropped }, as: .dropped)
                }
                link(.scan, step)
                box(.scan, "SCAN person", step) { shelf(PullRun.scores.indices.filter { step.places[$0] == .table }, as: .table) }
            }
        }
        .frame(maxWidth: 400)
    }

    /// Um operador, o número de `next()` que recebeu e as linhas que estão com ele.
    private func box(_ op: PullRun.Operator, _ name: String, _ step: PullRun.Step, @ViewBuilder content: () -> some View = { EmptyView() }) -> some View {
        let asked = step.asked.contains(op), calls = step.calls[op.rawValue]
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                heading(name, "next() ×\(calls)", asked: asked)
                heading(name, "×\(calls)", asked: asked)
            }
            content()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(asked ? 0.14 : 0), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(asked ? accent : Theme.hairline, lineWidth: asked ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func heading(_ name: String, _ calls: String, asked: Bool) -> some View {
        HStack(spacing: 6) {
            FigureTitle(name, mono: true).fixedSize()
            Spacer(minLength: 4)
            Text(calls)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: asked ? .bold : .regular, design: .monospaced))
                .foregroundStyle(asked ? accent : Theme.secondary)
                .contentTransition(.numericText())
                .fixedSize()
        }
    }

    /// O pedido que desce de um operador ao de baixo; aceso quando houve um neste passo.
    private func link(_ below: PullRun.Operator, _ step: PullRun.Step) -> some View {
        let lit = step.asked.contains(below)
        return Image(systemName: "arrow.up.arrow.down")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(lit ? accent : Theme.tertiary.opacity(0.5))
            .frame(height: 20 * scale.figureScale)
            .accessibilityHidden(true)
    }

    /// As linhas de um lugar; a altura é a mesma sem nenhuma.
    private func shelf(_ held: [Int], as place: PullRun.Place) -> some View {
        HStack(spacing: 4) {
            ForEach(held, id: \.self) { row in
                ScoreCell(score: PullRun.scores[row], place: place).matchedGeometryEffect(id: row, in: rows)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 26 * scale.figureScale, alignment: place == .out ? .center : .leading)
    }

    private var notes: [String] { [
        lang.t("Five rows in the table, each with its `score`. `open()` goes down the tree, and only `Sort` starts working in it.",
               "Cinco linhas na tabela, cada uma com o seu `score`. O `open()` desce a árvore, e só o `Sort` já trabalha nele."),
        lang.t("`Sort` asks `Filter`, which asks the scan. The 6 passes and goes up to `Sort`.",
               "O `Sort` pede ao `Filter`, que pede à varredura. O 6 passa e sobe para o `Sort`."),
        lang.t("One request to `Filter` costs two to the scan: NULL is not `true`, so it stays behind, and the 9 goes up.",
               "Um pedido ao `Filter` custa dois à varredura: NULL não é `true` e fica para trás, e o 9 sobe."),
        lang.t("The same again: the 2 is dropped and the 7 goes up.", "De novo: o 2 é descartado e o 7 sobe."),
        lang.t("The scan has no more rows. Only now can `Sort` put its three in order, and `open()` ends. Nothing has come out yet.",
               "A varredura não tem mais linhas. Só agora o `Sort` põe as três em ordem, e o `open()` acaba. Nada saiu ainda."),
        lang.t("The first `next()` of the query: `Limit` asks `Sort`, and the 9 comes out of memory.",
               "O primeiro `next()` da consulta: o `Limit` pede ao `Sort`, e o 9 sai da memória."),
        lang.t("The second one brings the 7. Below `Sort` nobody was called.", "O segundo traz o 7. Abaixo do `Sort` ninguém foi chamado."),
        lang.t("`Limit` already handed out its two: it answers `null` without asking anyone, and the 6 never comes out.",
               "O `Limit` já entregou as duas: responde `null` sem pedir a ninguém, e o 6 nunca sai."),
    ] }
}

private struct ScoreCell: View {
    @Environment(\.textScale) private var scale
    let score: Int?
    let place: PullRun.Place

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let dropped = place == .dropped
        let tint = place == .out ? Theme.pass : dropped ? Theme.tertiary : TokenPalette.identifier
        Text(score.map(String.init) ?? "NULL")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .strikethrough(dropped)
            .foregroundStyle(dropped ? Theme.secondary : Theme.text)
            .fixedSize()
            .padding(.horizontal, 5)
            .padding(.vertical, 4)
            .frame(minWidth: 26 * scale.figureScale)
            .background(tint.opacity(dropped ? 0 : 0.18), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: dropped ? [3, 3] : [])))
    }
}
