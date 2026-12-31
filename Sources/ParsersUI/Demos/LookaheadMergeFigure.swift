import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The same state as seen by LR(0), SLR, LR(1) and LALR: on which tokens each one reduces. In the
/// grammar where merging breaks things, the two LR(1) states are cards that the learner joins.
struct LookaheadMergeFigure: View {
    enum Example: CaseIterable { case pointer, merge, expression }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var example = Example.pointer
    @State var step = 0

    private static let order: [LRMethod] = [.lr0, .slr, .lr1, .lalr]

    var body: some View {
        let study = Study.all[example]!
        let current = min(photographed ?? step, 3)
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Grammar", "Gramática"), selection: $example.animation(nil), options: [
                (.pointer, app.t("pointer assignment", "atribuição com ponteiro")), (.merge, app.t("two that merge badly", "a fusão que estraga")),
                (.expression, app.t("expressions", "expressões")),
            ])
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: 4,
                message: message(study, Self.order[current]), kind: study.clashes(Self.order[current]) ? .error : .other,
                reserving: Self.order.map { message(study, $0) }
            )
            Columns(split: .fraction(0.4), stacked: room < 620) {
                DemoPanel { grammar(study) }
                DemoPanel {
                    PanelLabel(app.t("What the state does", "O que o estado faz"), note: study.prefixes.map { app.t("after ", "depois de ") + $0.joined(separator: " ") }.joined(separator: app.t(" or ", " ou ")))
                    comparison(study, current)
                }
            }
            if example == .merge {
                MergeGraph(split: study.tables[.lr1]!, joined: study.tables[.lalr]!, merged: Self.order[current] != .lr1) { merged in
                    step = merged ? 3 : 2
                }
            }
        }
        .onChange(of: example) { step = 0 }
    }

    private func grammar(_ study: Study) -> some View {
        let automaton = study.tables[.lr0]!.automaton
        let state = automaton.walk(study.prefixes[0]).states.last!
        return VStack(alignment: .leading, spacing: 10) {
            PanelLabel(app.t("Rules", "Regras"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(automaton.grammar.rules.indices.dropFirst(), id: \.self) { r in
                    Text("\(r). \(automaton.grammar.rules[r].text)")
                }
            }
            .font(.system(size: 12 * scale, design: .monospaced))
            .foregroundStyle(Theme.prose)
            PanelLabel(app.t("The state in question", "O estado em questão"))
            VStack(alignment: .leading, spacing: 4) {
                ForEach(automaton.states[state].items, id: \.self) { ItemText(automaton: automaton, item: $0, size: 13 * scale) }
            }
        }
    }

    private func comparison(_ study: Study, _ current: Int) -> some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                if study.prefixes.count > 1 { ParseTableCellView(text: app.t("after", "depois de"), tone: .header) }
                ForEach(study.columns, id: \.self) { ParseTableCellView(text: $0, tone: .header) }
                ParseTableCellView(text: app.t("states", "estados"), tone: .header)
            }
            ForEach(Array(Self.order.enumerated()), id: \.element) { i, method in
                let rows = study.rows(method)
                ForEach(Array(rows.enumerated()), id: \.offset) { n, row in
                    GridRow {
                        ParseTableCellView(text: n == 0 ? method.name : "", tone: i == current ? .axis : .header)
                        if study.prefixes.count > 1 { ParseTableCellView(text: row.after.map { $0.joined(separator: " ") }.joined(separator: ", ")) }
                        ForEach(study.columns, id: \.self) { token in
                            let actions = study.tables[method]!.actions[row.state][token] ?? []
                            ParseTableCellView(
                                text: actions.isEmpty ? "·" : actions.map(\.label).joined(separator: " / "),
                                tone: actions.count > 1 ? .clash : actions.isEmpty ? .empty : .body,
                                color: actions.first?.isShift == true ? Theme.link : TokenPalette.number
                            )
                        }
                        ParseTableCellView(text: n == 0 ? "\(study.tables[method]!.automaton.states.count)" : "")
                    }
                    .opacity(i <= current ? 1 : 0)
                    .accessibilityHidden(i > current)
                }
            }
        }
        .fixedSize()
        .motionSafeAnimation(.easeOut(duration: 0.25), value: current)
        .scrollingTable()
    }

    private func message(_ study: Study, _ method: LRMethod) -> String {
        let count = study.tables[method]!.automaton.states.count
        return switch (example, method) {
        case (.pointer, .lr0): app.t(
            "LR(0) reduces on any token. On <code>=</code> there was already a shift: conflict.",
            "O LR(0) reduz em qualquer token. No <code>=</code> já havia um shift: conflito.")
        case (.pointer, .slr): app.t(
            "SLR reduces on FOLLOW(R), which has <code>=</code> because <code>* R</code> can sit to the left of an <code>=</code>. In this state that never happens, but SLR can’t tell.",
            "O SLR reduz em FOLLOW(R), que tem <code>=</code> porque <code>* R</code> pode ficar à esquerda de um <code>=</code>. Neste estado isso não acontece, mas o SLR não sabe.")
        case (.pointer, .lr1): app.t(
            "LR(1) keeps, in each item, what can come after it here: only the end of the input. The conflict is gone, and there are now \(count) states.",
            "O LR(1) guarda em cada item o que pode vir depois dele aqui: só o fim da entrada. O conflito some, e os estados passam a \(count).")
        case (.pointer, .lalr): app.t(
            "LALR merges the states with the same core and is back to \(count). No other state had this core, so it keeps the right answer.",
            "O LALR junta os estados de mesmo miolo e volta a \(count). Nenhum outro tinha este miolo, e a resposta certa fica.")
        case (.merge, .lr0): app.t(
            "Two complete items in one state: LR(0) reduces by both on any token.",
            "Dois itens completos no mesmo estado: o LR(0) reduz pelos dois em qualquer token.")
        case (.merge, .slr): app.t(
            "FOLLOW(A) and FOLLOW(B) are both { d, e }: they’re computed over the whole grammar, without looking at how you got here.",
            "FOLLOW(A) e FOLLOW(B) são os dois { d, e }: a conta é da gramática inteira, sem olhar por onde se veio.")
        case (.merge, .lr1): app.t(
            "LR(1) has two states. After <code>a c</code>, A wants <code>d</code>; after <code>b c</code>, it wants <code>e</code>. Now drag one card onto the other.",
            "O LR(1) tem dois estados. Depois de <code>a c</code>, A pede <code>d</code>; depois de <code>b c</code>, pede <code>e</code>. Agora arraste um cartão sobre o outro.")
        case (.merge, .lalr): app.t(
            "The core is the same, so LALR merges them and adds up the lookaheads. How you got here is lost: two reduces on <code>d</code> and two on <code>e</code>.",
            "O miolo é o mesmo, então o LALR junta os dois e soma os lookaheads. Perdeu-se por onde se veio: dois reduces no <code>d</code> e dois no <code>e</code>.")
        case (.expression, .lr0): app.t(
            "LR(0) reduces on any token, and on <code>*</code> there was already a shift: conflict.",
            "O LR(0) reduz em qualquer token, e no <code>*</code> já havia um shift: conflito.")
        case (.expression, .slr): app.t(
            "SLR reduces only on FOLLOW(E), which is { + ) $ }. No <code>*</code> there, no conflict.",
            "O SLR só reduz em FOLLOW(E), que é { + ) $ }. Não há <code>*</code> ali, e o conflito some.")
        case (.expression, .lr1): app.t(
            "LR(1) tells apart being inside or outside parentheses: \(count) states, to solve a conflict that was already solved.",
            "O LR(1) distingue estar dentro ou fora de parênteses: \(count) estados, para resolver um conflito já resolvido.")
        case (.expression, .lalr): app.t(
            "LALR merges the two and is back to \(count). Nothing is lost here: each cell still has one action.",
            "O LALR junta os dois e volta a \(count). Aqui nada se perde: cada célula continua com uma ação só.")
        }
    }
}

/// A grammar in the four tables, and the paths that lead to the compared state.
private struct Study {
    let tables: [LRMethod: LRTable]
    let prefixes: [[String]]
    /// The tokens that matter; on the others, only LR(0) does anything.
    let columns: [String]

    init(_ grammar: ContextFreeGrammar, prefixes: [[String]], columns: [String]) {
        tables = Dictionary(uniqueKeysWithValues: LRMethod.allCases.map { ($0, LRTable(grammar, method: $0)) })
        self.prefixes = prefixes
        self.columns = columns
    }

    static let all: [LookaheadMergeFigure.Example: Study] = [
        .pointer: Study(.pointerAssignment, prefixes: [["L"]], columns: ["=", "*", "id", "$"]),
        .merge: Study(.mergeSensitive, prefixes: [["a", "c"], ["b", "c"]], columns: ["d", "e", "$"]),
        .expression: Study(.expression, prefixes: [["T"], ["(", "T"]], columns: ["+", "*", ")", "$"]),
    ]

    /// The states the paths lead to in this method; two paths to the same state are a single line.
    func rows(_ method: LRMethod) -> [(state: Int, after: [[String]])] {
        var rows: [(state: Int, after: [[String]])] = []
        for prefix in prefixes {
            let state = tables[method]!.automaton.walk(prefix).states.last!
            if let i = rows.firstIndex(where: { $0.state == state }) { rows[i].after.append(prefix) } else { rows.append((state, [prefix])) }
        }
        return rows
    }

    func clashes(_ method: LRMethod) -> Bool {
        rows(method).contains { row in tables[method]!.conflicts.contains { $0.state == row.state } }
    }
}

/// The LR(1) automaton of the grammar that LALR breaks. Dragging one of the two cards onto the
/// other merges them, and the edges go along.
private struct MergeGraph: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let split: LRTable
    let joined: LRTable
    let merged: Bool
    let merge: (Bool) -> Void
    @State private var dragged: (state: Int, by: CGSize)?

    private static let disc = CGSize(width: 34, height: 34), card = CGSize(width: 122, height: 50)
    private static let spots: [([String], CGPoint)] = [
        ([], CGPoint(x: 46, y: 174)), (["S"], CGPoint(x: 46, y: 290)), (["a"], CGPoint(x: 132, y: 92)), (["b"], CGPoint(x: 132, y: 256)),
        (["a", "A"], CGPoint(x: 272, y: 26)), (["a", "B"], CGPoint(x: 272, y: 76)), (["a", "c"], CGPoint(x: 272, y: 136)),
        (["b", "c"], CGPoint(x: 272, y: 212)), (["b", "B"], CGPoint(x: 272, y: 272)), (["b", "A"], CGPoint(x: 272, y: 322)),
        (["a", "A", "d"], CGPoint(x: 392, y: 26)), (["a", "B", "e"], CGPoint(x: 392, y: 76)),
        (["b", "B", "d"], CGPoint(x: 392, y: 272)), (["b", "A", "e"], CGPoint(x: 392, y: 322)),
    ]

    var body: some View {
        let automaton = split.automaton
        let first = automaton.walk(["a", "c"]).states.last!, second = automaton.walk(["b", "c"]).states.last!
        VStack(spacing: 10) {
            FitDiagram(natural: CGSize(width: 420, height: 348), readable: 0.84, upTo: scale * 1.3) { zoom in
                AutomatonGraph(
                    nodes: Self.spots.map { path, spot in
                        let state = automaton.walk(path).states.last!
                        let isCard = state == first || state == second
                        var center = merged && isCard ? CGPoint(x: spot.x, y: 174) : spot
                        if let dragged, dragged.state == state { center.x += dragged.by.width; center.y += dragged.by.height }
                        return GraphNode(id: state, center: center, size: isCard ? Self.card : Self.disc, round: !isCard)
                    },
                    edges: automaton.edges.map {
                        GraphEdge(from: $0.from, to: $0.to, label: $0.symbol, bend: 4, color: KindColor.of(automaton.grammar.kind($0.symbol)))
                    },
                    zoom: zoom
                ) { node in
                    if node.round {
                        StateDisc(name: "\(node.id)", zoom: zoom)
                    } else {
                        LookaheadCard(
                            table: merged ? joined : split,
                            state: merged ? joined.automaton.walk(["a", "c"]).states.last! : node.id,
                            clash: merged, zoom: zoom
                        )
                        .gesture(
                            DragGesture()
                                .onChanged { if !merged { dragged = (node.id, CGSize(width: $0.translation.width / zoom, height: $0.translation.height / zoom)) } }
                                .onEnded { drop in
                                    let gap = CGFloat(76) * (node.id == first ? 1 : -1)
                                    let near = abs(drop.translation.height / zoom - gap) < 40 && abs(drop.translation.width / zoom) < 80
                                    withAnimation(.smooth(duration: 0.4)) { dragged = nil; if near, !merged { merge(true) } }
                                }
                        )
                    }
                }
            }
            .motionSafeAnimation(.smooth(duration: 0.5), value: merged)
            Button(merged ? app.t("Separate them", "Separar") : app.t("Merge the two cards", "Juntar os dois cartões")) { merge(!merged) }
                .controlSize(.demo(scale))
        }
        .frame(maxWidth: .infinity)
    }
}

/// A state with each item's lookahead beside it.
private struct LookaheadCard: View {
    let table: LRTable
    let state: Int
    let clash: Bool
    let zoom: CGFloat

    var body: some View {
        let tint = clash ? Theme.fail : Theme.link
        let shape = RoundedRectangle(cornerRadius: 8 * zoom, style: .continuous)
        VStack(alignment: .leading, spacing: 3 * zoom) {
            ForEach(table.automaton.states[state].items.sorted { $0.rule < $1.rule }, id: \.self) { item in
                HStack(spacing: 6 * zoom) {
                    ItemText(automaton: table.automaton, item: item, size: 12 * zoom)
                    Spacer(minLength: 0)
                    Text(table.columns(of: item, in: state).joined(separator: " "))
                        .font(.system(size: 12 * zoom, weight: .bold, design: .monospaced))
                        .foregroundStyle(tint)
                }
            }
        }
        .padding(.horizontal, 10 * zoom)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.node.mix(with: tint, by: 0.14), in: shape)
        .overlay(shape.strokeBorder(tint, lineWidth: 1.8 * zoom))
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }
}
