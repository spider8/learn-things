import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 7: subqueries and CTEs.
enum C07SubqueryFigures: String, FigureGroup {
    case correlated = "correlated-subquery-loop"
    case fence = "cte-fence"
    case recursiveIterations = "recursive-cte-iterations"

    var body: some View {
        switch self {
        case .correlated: CorrelatedFigure()
        case .fence: FenceFigure()
        case .recursiveIterations: RecursiveIterationsFigure()
        }
    }
}

/// One round per step: the working table it reads, the rows it produces and the result that grows.
private struct RecursiveIterationsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = RecursionSketch.Mode.tree
    @Namespace private var rows

    var body: some View {
        let sketch = RecursionSketch(mode)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Query", "Consulta"), selection: $mode, options: RecursionSketch.Mode.allCases.map { ($0, name($0)) })
            FigureSteps(notes: sketch.rounds.indices.map { note(sketch, $0) }, pace: .milliseconds(2400)) { round in
                VStack(spacing: 14) {
                    SideBySide(alignment: .center) {
                        QueryLines(RecursionSketch.query(mode), lit: [round == 0 ? 0 : 2])
                        graph(sketch, round)
                    }
                    tables(sketch, round)
                }
            }
            .id(mode)
        }
    }

    private func name(_ mode: RecursionSketch.Mode) -> String {
        switch mode {
        case .tree: lang.t("categories, UNION ALL", "categorias, UNION ALL")
        case .union: lang.t("packages, UNION", "pacotes, UNION")
        case .unionAll: lang.t("packages, UNION ALL", "pacotes, UNION ALL")
        case .unionLevel: lang.t("packages, UNION with a level", "pacotes, UNION com nível")
        case .cycle: lang.t("packages, CYCLE", "pacotes, CYCLE")
        }
    }

    // MARK: The graph

    private static let tree = [
        NodeGraph.Node(name: "Eletrônicos", x: 0, y: 0.5), .init(name: "Computadores", x: 0.5, y: 0.12), .init(name: "Celulares", x: 0.5, y: 0.55),
        .init(name: "Áudio", x: 0.5, y: 0.95), .init(name: "Notebooks", x: 1, y: 0), .init(name: "Periféricos", x: 1, y: 0.4),
    ]
    private static let packages = [
        NodeGraph.Node(name: "app", x: 0, y: 0.5), .init(name: "web", x: 0.23, y: 0.15), .init(name: "db", x: 0.25, y: 0.95), .init(name: "template", x: 0.52, y: 0),
        .init(name: "http", x: 0.48, y: 0.42), .init(name: "net", x: 0.76, y: 0.95), .init(name: "util", x: 0.82, y: 0.08), .init(name: "log", x: 1, y: 0.6),
    ]

    private func graph(_ sketch: RecursionSketch, _ round: Int) -> some View {
        let now = sketch.rounds[round], reached = Set(sketch.result(through: round).map(\.node))
        let read = Set(now.read.map(\.node)), found = Set(now.produced.map(\.node))
        let start = mode == .tree ? "Eletrônicos" : "app"
        return NodeGraph(nodes: mode == .tree ? Self.tree : Self.packages, edges: mode == .tree ? RecursionSketch.categories : RecursionSketch.packages) { node in
            found.contains(node) ? .lit : reached.contains(node) || node == start ? .idle : .faded
        } hot: { from, to in
            round == 0 ? mode != .tree && from == start : read.contains(from)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Graph. Reached in this round: ", "Grafo. Alcançados nesta rodada: ") + found.sorted().joined(separator: ", "))
    }

    // MARK: The three tables

    private func tables(_ sketch: RecursionSketch, _ round: Int) -> some View {
        let now = sketch.rounds[round]
        let widest = sketch.rounds.max { $0.produced.count < $1.produced.count }!
        return SideBySide(spacing: 10) {
            ChipBox(title: "working table", detail: lang.t("what this round reads", "o que esta rodada lê"), tint: RowInk.left) {
                ForEach(now.read) { chip($0, tint: RowInk.left).matchedGeometryEffect(id: $0.id, in: rows) }
                if now.read.isEmpty { FigureNote(lang.t("empty: the anchor does not read it", "vazia: a âncora não a lê")).fixedSize() }
            } most: { ForEach(widest.produced) { chip($0, tint: RowInk.left) } }
            ChipBox(title: lang.t("new rows", "linhas novas"), detail: lang.t("what this round produces", "o que esta rodada produz")) {
                ForEach(now.produced) { row in
                    chip(row, tint: RowInk.work, look: row.duplicate ? .gone : .lit).matchedGeometryEffect(id: row.id, in: rows)
                }
                if now.produced.isEmpty { FigureNote(lang.t("none", "nenhuma")).fixedSize() }
            } most: { ForEach(widest.produced) { chip($0, tint: RowInk.work) } }
            ChipBox(title: lang.t("result", "resultado"), detail: lang.many(sketch.result(through: round).count, "row so far", "rows so far", "linha até aqui", "linhas até aqui"), tint: RowInk.kept) {
                ForEach(sketch.result(through: round)) { chip($0, tint: $0.inCycle ? RowInk.dropped : RowInk.kept) }
            } most: { ForEach(sketch.result(through: sketch.rounds.count)) { chip($0, tint: RowInk.kept) } }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func chip(_ row: RecursionSketch.Row, tint: Color, look: RowLook = .idle) -> some View {
        let level = mode == .unionLevel || mode == .cycle ? " \(row.level)" : ""
        return RowChip(text: row.node + level, tint: row.inCycle ? RowInk.dropped : tint, look: look)
    }

    // MARK: As notas

    private func list(_ rows: [RecursionSketch.Row]) -> String {
        let names = rows.map { "`\($0.node)`" }
        return names.count < 2 ? names.joined() : names.dropLast().joined(separator: ", ") + lang.t(" and ", " e ") + names.last!
    }

    private func note(_ sketch: RecursionSketch, _ round: Int) -> String {
        let now = sketch.rounds[round], twice = now.produced.filter(\.duplicate), marked = now.produced.filter(\.inCycle)
        let last = round == sketch.rounds.count - 1
        if round == 0 {
            return lang.t("The anchor runs once and returns \(list(now.produced)). The rows go to the result and are the first working table.",
                          "A âncora roda uma vez e devolve \(list(now.produced)). As linhas vão para o resultado e são a primeira working table.")
        }
        var note = lang.t("Round \(round) reads only the \(now.read.count == 1 ? "row" : "\(now.read.count) rows") from the previous one",
                          "A rodada \(round) lê só \(now.read.count == 1 ? "a linha" : "as \(now.read.count) linhas") da anterior")
        if now.produced.isEmpty {
            return note + lang.t(" and finds no child. No new row: the recursion **stops**, with \(lang.many(sketch.result(through: round).count, "row", "rows", "linha", "linhas")).",
                                 " e não acha nenhum filho. Nenhuma linha nova: a recursão **para**, com \(lang.many(sketch.result(through: round).count, "row", "rows", "linha", "linhas")).")
        }
        note += lang.t(" and finds \(list(now.produced)).", " e acha \(list(now.produced)).")
        if !twice.isEmpty {
            note += now.added.isEmpty
                ? lang.t(" All of them were already in the result. With no new row, the recursion **stops**.", " Todas já estavam no resultado. Sem linha nova, a recursão **para**.")
                : mode == .unionLevel
                    ? lang.t(" `UNION` drops the repeated pair (`\(twice[0].node)`, \(twice[0].level)).", " O `UNION` descarta o par repetido (`\(twice[0].node)`, \(twice[0].level)).")
                    : lang.t(" `UNION` drops \(list(twice)), which is already there.", " O `UNION` descarta \(list(twice)), que já estava lá.")
        }
        if !marked.isEmpty {
            note += last ? lang.t(" It closes a cycle and is not expanded. The recursion **stops**.", " Ela fecha um ciclo e não é expandida. A recursão **para**.")
                : lang.t(" The ones in red close a cycle: they go to the result and are not expanded.", " As vermelhas fecham um ciclo: vão para o resultado e não são expandidas.")
        }
        if last, sketch.endless {
            note += lang.t(" `util` and `log` take turns forever. The figure stops here; **the server would go on**.", " `util` e `log` se revezam para sempre. A figura para aqui; **o servidor continuaria**.")
        } else if mode == .unionLevel, round == 5 {
            note += lang.t(" `util` is back, but (`util`, 6) is not the row (`util`, 4).", " O `util` voltou, mas (`util`, 6) não é a linha (`util`, 4).")
        }
        return note
    }
}
