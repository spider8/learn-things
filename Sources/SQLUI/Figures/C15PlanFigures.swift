import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 15: the plan executing, and what the estimate decides.
enum C15PlanFigures: String, FigureGroup {
    case planOnDemand = "plan-on-demand"
    case estimatePicksTheJoin = "estimate-picks-the-join"
    case independenceGrid = "independence-grid"
    case genericPlanSwitch = "generic-plan-switch"

    var body: some View {
        switch self {
        case .planOnDemand: PlanOnDemandFigure()
        case .estimatePicksTheJoin: JoinChoiceFigure()
        case .independenceGrid: IndependenceGridFigure()
        case .genericPlanSwitch: PlanCacheFigure()
        }
    }
}

// MARK: The plan asking for rows

private struct PlanOnDemandFigure: View {
    fileprivate enum Moment { case idle, outer(Int), inner(Int), all }

    @Environment(\.appLanguage) private var lang

    private static let moments: [Moment] = [.idle, .outer(0), .inner(0), .outer(1), .inner(1), .outer(2), .inner(2), .all]

    var body: some View {
        FigureSteps(notes: Self.moments.map(note)) { PlanTreeStage(moment: Self.moments[$0]) }
    }

    private func note(_ moment: Moment) -> String {
        let first = JoinCosts.first
        switch moment {
        case .idle:
            return lang.t("Three nodes, and nothing has run yet. The root will ask its children for rows, one at a time.",
                          "Três nós, e nada rodou ainda. A raiz vai pedir linhas aos filhos, uma de cada vez.")
        case .outer(0):
            return lang.t("The root asks the **outer** child for a row. The scan walks the table until one passes the filter: customer 7.",
                          "A raiz pede uma linha ao filho **externo**. O scan anda pela tabela até uma passar no filtro: o cliente 7.")
        case .inner(0):
            return lang.t("With that customer, the **inner** child runs for the first time (`c.id = 7`) and hands over 413 orders. That is one loop.",
                          "Com esse cliente, o filho **interno** roda pela primeira vez (`c.id = 7`) e entrega 413 pedidos. Isso é um loop.")
        case .outer(let i):
            return lang.t("The orders of the previous customer are over, so the root asks the outer child for the next one: customer \(first[i].client).",
                          "Os pedidos do cliente anterior acabaram, e a raiz pede o seguinte ao filho externo: o cliente \(first[i].client).")
        case .inner(let i):
            return lang.t("The inner child runs again from the start, now with `c.id = \(first[i].client)`: loop \(i + 1), \(first[i].orders) orders.",
                          "O filho interno roda de novo, do começo, agora com `c.id = \(first[i].client)`: loop \(i + 1), \(first[i].orders) pedidos.")
        case .all:
            return lang.t("At the end, 2,000 loops. The plan shows the **average** per loop, 2.07 rows; the total is `rows × loops`, about 4,134.",
                          "No fim, 2.000 loops. O plano mostra a **média** por loop, 2,07 linhas; o total é `rows × loops`, cerca de 4.134.")
        }
    }
}

private struct PlanTreeStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var chips
    let moment: PlanOnDemandFigure.Moment

    /// How many customers have already left the outer side, and how many have gone through the inner one.
    private var outer: Int {
        switch moment {
        case .idle: 0
        case .outer(let i), .inner(let i): i + 1
        case .all: JoinCosts.realRows
        }
    }
    private var inner: Int {
        switch moment {
        case .idle: 0
        case .outer(let i): i
        case .inner(let i): i + 1
        case .all: JoinCosts.realRows
        }
    }
    private var orders: Int { inner == JoinCosts.realRows ? JoinCosts.joined : JoinCosts.first.prefix(inner).reduce(0) { $0 + $1.orders } }

    private var runningOuter: Bool { if case .outer = moment { true } else { false } }
    private var runningInner: Bool { if case .inner = moment { true } else { false } }
    private var client: Int? {
        switch moment {
        case .outer(let i), .inner(let i): JoinCosts.first[i].client
        default: nil
        }
    }

    var body: some View {
        VStack(spacing: 46 * scale.figureScale) {
            card("Nested Loop", lang.t("joins the two sides", "junta os dois lados"), tint: TokenPalette.keyword, active: !{ if case .idle = moment { true } else { false } }(),
                 guess: JoinCosts.joinedGuess, loops: outer > 0 ? 1 : 0, rows: orders)
                .wireEnd("root")
                .frame(maxWidth: 260 * scale.figureScale)
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 6) {
                    card("Seq Scan", lang.t("on customers_g · outer side", "em customers_g · lado externo"), tint: AccessInk.seqScan, active: runningOuter, guess: JoinCosts.blindRows, loops: outer > 0 ? 1 : 0, rows: outer)
                        .wireEnd("outer")
                    slot(shown: runningOuter)
                }
                VStack(spacing: 6) {
                    card("Index Scan", lang.t("on orders_g · inner side", "em orders_g · lado interno"), tint: AccessInk.indexScan, active: runningInner, guess: 4, loops: inner, rows: orders)
                        .wireEnd("inner")
                    slot(shown: runningInner)
                }
            }
        }
        .wires([
            Wire(from: "root", to: "outer", tint: runningOuter ? AccessInk.now : Theme.tertiary, lit: runningOuter),
            Wire(from: "root", to: "inner", tint: runningInner ? AccessInk.now : Theme.tertiary, lit: runningInner),
        ])
        .frame(maxWidth: 560 * scale.figureScale)
    }

    /// The current customer, which comes out of the outer side and becomes the inner side's parameter.
    private func slot(shown: Bool) -> some View {
        ZStack {
            KeyChip("c.id = 000", tint: AccessInk.now, look: .lit).hidden()
            if shown, let client {
                KeyChip("c.id = \(client)", tint: AccessInk.now, look: .lit).matchedGeometryEffect(id: "client", in: chips)
            }
        }
    }

    private func card(_ name: String, _ place: String, tint: Color, active: Bool, guess: Int, loops: Int, rows: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 6) {
            VStack(spacing: 1) {
                Text(name).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(tint)
                Text(place).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
            }
            Divider()
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
                line(lang.t("expected rows", "linhas esperadas"), lang.number(guess), Theme.secondary)
                line("loops", loops == 0 ? "—" : lang.number(loops), loops > 1 ? AccessInk.now : Theme.text)
                line(lang.t("rows per loop", "linhas por loop"), loops == 0 ? "—" : average(rows, loops), Theme.text)
                line(lang.t("total rows", "linhas no total"), loops == 0 ? "—" : lang.number(rows), AccessInk.kept)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(0.07), in: shape)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(active ? AccessInk.now : tint.opacity(0.45), lineWidth: active ? 1.75 : 1))
        .accessibilityElement(children: .combine)
    }

    private func average(_ rows: Int, _ loops: Int) -> String {
        rows % loops == 0 ? lang.number(rows / loops) : lang.fraction(Double(rows) / Double(loops), digits: 2)
    }

    private func line(_ label: String, _ value: String, _ tint: Color) -> some View {
        GridRow {
            Text(label).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(value)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .gridColumnAlignment(.trailing)
                .fixedSize()
        }
    }
}

// MARK: The estimate picks the join

private struct JoinChoiceFigure: View {
    private enum Known: Hashable { case columns, pair, custom }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var guess = Double(JoinCosts.blindRows)

    private var estimate: Double { photographed.map { [Double(JoinCosts.blindRows), Double(JoinCosts.informedRows), 700][$0 % 3] } ?? guess }

    private var known: Binding<Known> {
        Binding {
            switch Int(estimate.rounded()) {
            case JoinCosts.blindRows: .columns
            case JoinCosts.informedRows: .pair
            default: .custom
            }
        } set: { known in
            withAnimation(.snappy) {
                switch known {
                case .columns: guess = Double(JoinCosts.blindRows)
                case .pair: guess = Double(JoinCosts.informedRows)
                case .custom: guess = 700
                }
            }
        }
    }

    private static let tint: [JoinCosts.Method: Color] = [.nestedLoop: AccessInk.indexScan, .hashJoin: AccessInk.bitmapScan]

    var body: some View {
        let method = JoinCosts.choice(rows: estimate), tint = Self.tint[method]!
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What the planner knows", "O que o planner sabe"), selection: known, options: [
                (.columns, lang.t("each column", "cada coluna")), (.pair, "CREATE STATISTICS"), (.custom, lang.t("my own guess", "um palpite meu")),
            ])
            CurveChart(
                curves: JoinCosts.Method.allCases.map { method in
                    .init(name: method.rawValue, tint: Self.tint[method]!, points: JoinCosts.points.map { (Double($0.rows), method == .hashJoin ? $0.hash : $0.nested) },
                          labelAt: method == .hashJoin ? 60 : 1100, side: .top)
                },
                marks: [.init(x: Double(JoinCosts.realRows), name: lang.t("real: 2,000", "real: 2.000"), tint: AccessInk.kept)],
                cursor: Binding { estimate } set: { guess = $0 },
                cursorName: lang.t("customers the planner expects", "clientes que o planner espera"),
                x: 20...20_000, y: 0...22_000, ticks: ([20, 100, 1000, 10_000], [0, 5000, 10_000, 15_000, 20_000]),
                format: ({ lang.number(Int($0.rounded())) }, { lang.number(Int($0)) }),
                titles: (lang.t("customers that pass the filter", "clientes que passam no filtro"), lang.t("cost, in the planner's units", "custo, na unidade do planner")),
                summary: lang.t("The cost of a Nested Loop and of a Hash Join as the outer side grows. They cross at about 270 customers.",
                                "O custo de um Nested Loop e de um Hash Join conforme o lado externo cresce. Eles se cruzam perto de 270 clientes."))
            ValueSlider(label: lang.t("the planner expects", "o planner espera"), value: Binding { estimate } set: { guess = $0 }, range: 20...20_000, text: lang.number(Int(estimate.rounded())), logarithmic: true)
            HStack(spacing: 8) {
                FigureNote(lang.t("it picks", "ele escolhe"))
                Text(method.rawValue)
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint)
                    .contentTransition(.opacity)
            }
            ScoreRow {
                ScoreTile(lang.number(JoinCosts.innerRuns(method)), lang.t("runs of the inner side", "execuções do lado interno"), tint: tint)
                ScoreTile(lang.number(JoinCosts.pages(method)), lang.t("pages read", "páginas lidas"), tint: tint)
                ScoreTile(lang.number(Int(JoinCosts.cost(method, rows: Double(JoinCosts.realRows)).rounded())), lang.t("cost at the real size", "custo no tamanho real"), tint: tint)
            }
            FigureNote(note(estimate), reserving: [20, JoinCosts.blindRows, 700, 20_000].map { note(Double($0)) }, lines: .center)
                .frame(maxWidth: 560 * scale.figureScale)
        }
        .frame(maxWidth: 640 * scale.figureScale)
        .animation(.snappy, value: method)
    }

    /// The same plan serves many guesses; what changes is how far off this one was.
    private func note(_ estimate: Double) -> String {
        let guess = estimate.rounded(), real = Double(JoinCosts.realRows)
        let times = max(guess, real) / min(guess, real)
        let much = lang.fraction(times, digits: times < 10 && times.rounded() != times ? 1 : 0)
        guard JoinCosts.choice(rows: estimate) == .hashJoin else {
            return lang.t("Any guess below about 270 customers gives this same plan. This one is \(much) times too low **and** on the other side of the crossing: that is why it hurts.",
                          "Qualquer palpite abaixo de uns 270 clientes dá este mesmo plano. Este é \(much) vezes menor que o real **e** está do outro lado do cruzamento: por isso ele pesa.")
        }
        let same = lang.t("Any guess above about 270 customers gives this same plan. ", "Qualquer palpite acima de uns 270 clientes dá este mesmo plano. ")
        guard times >= 1.05 else {
            return same + lang.t("This one is almost exact, but it didn't have to be: being on the right side of the crossing is enough.",
                                 "Este é quase exato, mas nem precisava: basta estar do lado certo do cruzamento.")
        }
        return same + (guess < real
            ? lang.t("This one is \(much) times too low, and nothing changes.", "Este é \(much) vezes menor que o real, e nada muda.")
            : lang.t("This one is \(much) times too high, and nothing changes.", "Este é \(much) vezes maior que o real, e nada muda."))
    }
}

// MARK: The city by state grid

private struct IndependenceGridFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = CityStateGrid.Knowledge.columns
    @State private var city = 7
    @State private var state = 7

    private var knowledge: CityStateGrid.Knowledge { photographed.map { CityStateGrid.Knowledge.allCases[$0 % 4] } ?? chosen }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What the grid shows", "O que a grade mostra"), selection: Binding { knowledge } set: { chosen = $0 }, options: [
                (.columns, lang.t("each column", "cada coluna")), (.dependencies, "dependencies"), (.mcv, "mcv"), (.table, lang.t("the table", "a tabela")),
            ])
            grid
            LiveSQL("WHERE city = '\(CityStateGrid.name(city))' AND state = '\(CityStateGrid.states[state])'")
            ScoreRow {
                let real = CityStateGrid.count(.table, city: city, state: state), guess = CityStateGrid.count(knowledge, city: city, state: state)
                ScoreTile(knowledge == .table ? "—" : lang.number(guess), lang.t("the planner expects", "o planner espera"), tint: AccessInk.now, minimum: 130)
                ScoreTile(lang.number(real), lang.t("rows in the table", "linhas na tabela"), tint: AccessInk.kept, minimum: 130)
            }
            FigureNote(note(knowledge), reserving: CityStateGrid.Knowledge.allCases.map(note), lines: .center).frame(maxWidth: 560 * scale.figureScale)
        }
        .animation(.snappy, value: knowledge)
    }

    private var grid: some View {
        let s = scale.figureScale
        return Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.frame(width: 1, height: 1).gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(0..<10, id: \.self) { i in header(CityStateGrid.states[i], on: i == state) }
            }
            ForEach(0..<10, id: \.self) { row in
                GridRow {
                    header(CityStateGrid.name(row), on: row == city).gridColumnAlignment(.trailing).padding(.trailing, 4)
                    ForEach(0..<10, id: \.self) { column in
                        cell(row, column).frame(minWidth: 22, idealWidth: 38 * s, maxWidth: 44 * s).frame(height: 23 * s)
                    }
                }
            }
            GridRow {
                Color.clear.frame(width: 1, height: 1).gridCellUnsizedAxes([.horizontal, .vertical])
                Text(lang.t("and 40 more cities, five per state", "e mais 40 cidades, cinco por UF"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
                    .gridCellColumns(10)
            }
        }
        .frame(maxWidth: 560 * s)
    }

    private func header(_ text: String, on: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: on ? .bold : .regular))
            .foregroundStyle(on ? AccessInk.now : Theme.secondary)
            .fixedSize()
    }

    private func cell(_ row: Int, _ column: Int) -> some View {
        let count = CityStateGrid.count(knowledge, city: row, state: column), on = row == city && column == state
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        let strength = count <= 1 ? 0.04 : count < 1000 ? 0.22 : 0.8
        return Button {
            (city, state) = (row, column)
        } label: {
            shape.fill(AccessInk.table.opacity(strength))
                .overlay(shape.strokeBorder(on ? AccessInk.now : AccessInk.table.opacity(0.3), lineWidth: on ? 2 : 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(CityStateGrid.name(row)), \(CityStateGrid.states[column])")
        .accessibilityValue(lang.t("\(count) rows", "\(count) linhas"))
        .help(lang.t("\(lang.number(count)) rows", "\(lang.number(count)) linhas"))
    }

    private func note(_ knowledge: CityStateGrid.Knowledge) -> String {
        switch knowledge {
        case .columns:
            lang.t("2% of the rows times 10% of the rows: **200 in every cell**, 500 occupied cells. Nobody told the planner that the two columns walk together.",
                   "2% das linhas vezes 10% das linhas: **200 em toda célula**, 500 células ocupadas. Ninguém contou ao planner que as duas colunas andam juntas.")
        case .dependencies:
            lang.t("The city determines the state, so the second condition stops counting: **2,000 along the whole row**. Right for SC, wrong for a pair that does not exist.",
                   "A cidade determina a UF, então a segunda condição deixa de contar: **2.000 na linha inteira**. Certo para SC, errado para um par que não existe.")
        case .mcv:
            lang.t("The list keeps the pairs that exist, each with its frequency. A pair that is not on it gets **1**, the smallest estimate there is.",
                   "A lista guarda os pares que existem, cada um com a sua frequência. Um par fora dela recebe **1**, a menor estimativa que há.")
        case .table:
            lang.t("What is really there: each city sits in one state, and only **50 of the 500 cells** have rows.",
                   "O que existe de verdade: cada cidade mora numa UF só, e apenas **50 das 500 células** têm linhas.")
        }
    }
}

// MARK: Whether the generic plan gets in

private struct PlanCacheFigure: View {
    private typealias Status = PlanCacheRule.Status

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = PlanCacheRule(presets[0])

    private static let presets: [[Status]] = [
        [.entregue, .estornado, .entregue, .entregue, .entregue],
        [.entregue, .estornado, .entregue, .estornado, .entregue],
        [.entregue, .pago, .pendente, .estornado, .estornado],
    ]

    private var rule: PlanCacheRule { photographed.map { PlanCacheRule(Self.presets[$0 % 3]) } ?? chosen }

    var body: some View {
        let rule = rule
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The first five executions", "As cinco primeiras execuções"), selection: Binding { Self.presets.firstIndex(of: rule.runs) ?? -1 } set: { if $0 >= 0 { chosen = PlanCacheRule(Self.presets[$0]) } },
                         options: [(0, "4 entregue + 1 estornado"), (1, "3 + 2"), (2, lang.t("one of each", "um de cada")), (-1, lang.t("mine", "a minha"))])
            bars(rule)
            verdict(rule)
            FigureNote(note(rule.goesGeneric), reserving: [note(true), note(false)], lines: .center).frame(maxWidth: 560 * scale.figureScale)
        }
        .animation(.snappy, value: rule)
    }

    private static let top = 5000.0

    private func bars(_ rule: PlanCacheRule) -> some View {
        let s = scale.figureScale, height = 150 * s
        return VStack(spacing: 6) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(0..<5, id: \.self) { i in
                        let cost = rule.runs[i].cost
                        VStack(spacing: 3) {
                            Text(lang.number(Int(cost))).font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit()).foregroundStyle(Theme.secondary).fixedSize()
                            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(AccessInk.table.opacity(0.45)).frame(height: max(cost / Self.top * height, 3))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                level(PlanCacheRule.genericCost, height, tint: AccessInk.bitmapScan, dash: [])
                level(rule.average, height, tint: AccessInk.now, dash: [5, 4])
            }
            .frame(height: height + 20 * s, alignment: .bottom)
            HStack(spacing: 8) {
                ForEach(0..<5, id: \.self) { i in
                    Menu {
                        ForEach(Status.allCases, id: \.self) { status in
                            Button(status.rawValue) {
                                var runs = rule.runs
                                runs[i] = status
                                chosen = PlanCacheRule(runs)
                            }
                        }
                    } label: {
                        VStack(spacing: 1) {
                            Text(verbatim: lang.t("#\(i + 1)", "\(i + 1)ª")).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                            Text(rule.runs[i].rawValue).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.85)
                            Image(systemName: "chevron.up.chevron.down").font(Theme.scaled(10, scale: scale, maxFactor: 1.2)).foregroundStyle(Theme.tertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("Execution \(i + 1)", "Execução \(i + 1)"))
                    .accessibilityValue(rule.runs[i].rawValue)
                }
            }
            FlowLayout(spacing: 16) {
                key(lang.t("generic plan: 2,970", "plano genérico: 2.970"), AccessInk.bitmapScan, dash: [])
                key(lang.t("average of the five: \(lang.number(Int(rule.average.rounded())))", "média das cinco: \(lang.number(Int(rule.average.rounded())))"), AccessInk.now, dash: [5, 4])
            }
        }
        .frame(maxWidth: 520 * s)
    }

    private func level(_ cost: Double, _ height: CGFloat, tint: Color, dash: [CGFloat]) -> some View {
        Line().stroke(tint, style: StrokeStyle(lineWidth: 2, dash: dash)).frame(height: 2).padding(.bottom, cost / Self.top * height)
    }

    private func key(_ text: String, _ tint: Color, dash: [CGFloat]) -> some View {
        HStack(spacing: 6) {
            Line().stroke(tint, style: StrokeStyle(lineWidth: 2, dash: dash)).frame(width: 22, height: 2)
            Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium).monospacedDigit()).foregroundStyle(tint).contentTransition(.numericText()).fixedSize()
        }
    }

    private func verdict(_ rule: PlanCacheRule) -> some View {
        let generic = rule.goesGeneric, tint = generic ? AccessInk.bitmapScan : AccessInk.table
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 5) {
            Text(lang.t("6th execution, with 'estornado'", "6ª execução, com 'estornado'"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.secondary)
            Text(generic ? "status = $1" : "status = 'estornado'")
                .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(tint)
            FlowLayout(spacing: 14) {
                fact(generic ? PlanCacheRule.genericNode : Status.estornado.node, Theme.text)
                fact(lang.t("expects \(lang.number(generic ? PlanCacheRule.genericRows : Status.estornado.expected))", "espera \(lang.number(generic ? PlanCacheRule.genericRows : Status.estornado.expected))"), generic ? AccessInk.wasted : Theme.text)
                fact(lang.t("200 real rows", "200 linhas reais"), AccessInk.kept)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private func fact(_ text: String, _ tint: Color) -> some View {
        Text(text).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium).monospacedDigit()).foregroundStyle(tint).fixedSize()
    }

    private func note(_ generic: Bool) -> String {
        generic
            ? lang.t("The generic plan costs less than the average, so it goes in, and stays for **every** value from now on. Swap one box to change the verdict.",
                     "O genérico custa menos que a média, então ele entra, e fica para **todo** valor daqui em diante. Troque uma caixa para mudar o veredito.")
            : lang.t("The average is below the generic plan: PostgreSQL keeps planning with the value in sight, and compares again on the next execution.",
                     "A média está abaixo do genérico: o PostgreSQL continua planejando com o valor à vista, e compara de novo na execução seguinte.")
    }
}

/// A horizontal line, at mid-height.
struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
