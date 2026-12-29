import Charts
import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 14: em que ponto o índice deixa de valer a pena.
enum C14CostFigures: String, FigureGroup {
    case accessCostCrossover = "access-cost-crossover"

    var body: some View {
        switch self {
        case .accessCostCrossover: AccessCostFigure()
        }
    }
}

private struct AccessCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var column = AccessCosts.Column.id
    @State private var ssd = false
    @State private var share = 20.0

    private static let tint: [AccessCosts.Path: Color] = [.seqScan: AccessInk.seqScan, .indexScan: AccessInk.indexScan, .bitmap: AccessInk.bitmapScan]

    private var at: Double { photographed.map { [20, 1, 75][$0 % 3] } ?? share }

    var body: some View {
        let costs = AccessCosts(column, ssd: ssd), choice = costs.choice(share: at), crossing = costs.crossing
        VStack(spacing: 14) {
            PickerRow {
                NamedPicker(label: lang.t("Column", "Coluna"), selection: $column, options: AccessCosts.Column.allCases.map { ($0, $0.rawValue) })
                NamedPicker(label: "random_page_cost", selection: $ssd, options: [(false, "4"), (true, lang.fraction(1.1))])
            }
            QueryText("SELECT * FROM eventos WHERE \(column.rawValue) BETWEEN 1 AND \(rows(at))", reserving: ["SELECT * FROM eventos WHERE usuario_id BETWEEN 1 AND 200000"])
            CurveChart(
                curves: AccessCosts.Path.allCases.map { path in
                    .init(name: path.rawValue, tint: Self.tint[path]!, points: costs.points.map { ($0.share, costs.cost(path, share: $0.share)) }, labelAt: label(path).at, side: label(path).side)
                },
                marks: [.init(x: crossing, name: lang.t("from here on, everything", "daqui em diante, tudo"), tint: Theme.secondary)],
                cursor: Binding { at } set: { share = $0 },
                cursorName: lang.t("share of the table", "fração da tabela"),
                x: 0.1...100, y: 0...11_500, ticks: ([20, 40, 60, 80, 100], [0, 2000, 4000, 6000, 8000, 10_000]),
                format: ({ lang.percent($0) }, { lang.grouped(Int($0)) }),
                titles: (lang.t("share of the table that the query asks for", "fração da tabela que a consulta pede"), lang.t("cost, in the planner's units", "custo, na unidade do planner")),
                logarithmic: (false, false),
                summary: lang.t("The cost of the three paths as the query asks for more of the table. The Seq Scan always costs 4,525 and wins from \(lang.percent(crossing)) on.",
                                "O custo dos três caminhos conforme a consulta pede mais da tabela. O Seq Scan custa sempre 4.525 e ganha a partir de \(lang.percent(crossing))."))
            ValueSlider(label: lang.t("rows asked for", "linhas pedidas"), value: Binding { at } set: { share = $0 }, range: 0.1...100, text: lang.percent(at, digits: at < 10 ? 1 : 0))
            ScoreRow {
                ForEach(AccessCosts.Path.allCases, id: \.self) { path in
                    ScoreTile(lang.grouped(Int(costs.cost(path, share: at).rounded())), path.rawValue, tint: Self.tint[path]!, lit: path == choice, minimum: 84)
                }
                ScoreTile(lang.grouped(AccessCosts.pages(column, share: at)), lang.t("pages with a row", "páginas com linhas"), tint: AccessInk.table, minimum: 84)
            }
            FigureNote(note(column, ssd), reserving: AccessCosts.Column.allCases.flatMap { [note($0, false), note($0, true)] }, lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
        .animation(.snappy, value: choice)
    }

    private func rows(_ share: Double) -> Int { max(Int((share / 100 * Double(column.distinct)).rounded()), 1) }

    /// Onde o nome de cada curva não encosta em outra.
    private func label(_ path: AccessCosts.Path) -> (at: Double, side: AnnotationPosition) {
        switch (path, column, ssd) {
        case (.seqScan, .id, _): (14, .top)
        case (.seqScan, .user, false): (12, .top)
        case (.seqScan, .user, true): (14, .top)
        case (.indexScan, .id, _): (36, .bottomTrailing)
        case (.indexScan, .user, false): (40, .top)
        case (.indexScan, .user, true): (44, .bottomTrailing)
        case (.bitmap, .id, false): (84, .topLeading)
        case (.bitmap, .id, true): (66, .topLeading)
        case (.bitmap, .user, false): (60, .bottomTrailing)
        case (.bitmap, .user, true): (62, .topLeading)
        }
    }

    private func note(_ column: AccessCosts.Column, _ ssd: Bool) -> String {
        switch (column, ssd) {
        case (.id, false):
            lang.t("The rows with neighboring ids sit together. Asking for 20% of them means reading 20% of the pages, in order, and the index wins up to 58%.",
                   "As linhas de ids vizinhos estão juntas. Pedir 20% delas é ler 20% das páginas, em ordem, e o índice ganha até 58%.")
        case (.user, false):
            lang.t("The rows of each user are scattered. At 2% every page already has one, and the `Index Scan` would visit them out of order: it loses before 1%. The bitmap puts the pages in order and holds up to half the table.",
                   "As linhas de cada usuário estão espalhadas. Com 2%, toda página já tem alguma, e o `Index Scan` as visitaria fora de ordem: ele perde antes de 1%. O bitmap põe as páginas em ordem e aguenta até metade da tabela.")
        case (.id, true):
            lang.t("With `random_page_cost = 1.1`, a page out of order costs almost the same as one in order, as on an SSD. This index already read in order, so the crossing only moves from 58% to 74%.",
                   "Com `random_page_cost = 1.1`, uma página fora de ordem custa quase o mesmo que uma em ordem, como num SSD. Este índice já lia em ordem, e o cruzamento só passa de 58% para 74%.")
        case (.user, true):
            lang.t("This is where the setting weighs most: with 2% of the rows, the `Index Scan` drops from 6,204 to 1,767. It ties with the bitmap, and the crossing moves from 50% to 67%.",
                   "É aqui que a configuração mais pesa: com 2% das linhas, o `Index Scan` cai de 6.204 para 1.767. Ele empata com o bitmap, e o cruzamento passa de 50% para 67%.")
        }
    }
}
