import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "LR parser, step by step": a stack of states and symbols, the trees that grow from the leaves to
/// the root, the items of the state on top and the ACTION and GOTO tables.
struct LRDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State var source = "1 + 2 * 3"
    @State var step = 0
    /// The size of the largest forest in each input's trace, measured once.
    @State private var forests = BoundedCache<String, CGSize>(capacity: 8)

    var body: some View {
        if let lr = app.engine.slrTables() {
            content(lr)
        }
    }

    // Each input's trace stays in the engine's cache: a player step only redraws.
    private func content(_ lr: SLRTables) -> some View {
        let outcome = InputLimit.stepByStep.run(source, language: app.language) { try app.engine.lrTrace($0) }
        return VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "1 + * 2"], label: app.t("LR parser input", "Entrada do parser LR"))
            switch outcome {
            case .success(let trace): steps(lr, trace, forest: forests.value(for: source) { TreeView.size(of: trace.steps.map(\.roots)) })
            case .failure(let error): DemoFailure(message: error.message)
            }
        }
        .onChange(of: source) { step = 0 }
    }

    @ViewBuilder
    private func steps(_ lr: SLRTables, _ trace: StepTrace<LRStep>, forest: CGSize) -> some View {
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        if let current {
            StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
            Columns(stacked: room < 520) {
                DemoPanel {
                    PanelLabel(app.t("Input", "Entrada"))
                    TokenStrip(tokens: trace.tokens, position: current.pos)
                }
                DemoPanel {
                    PanelLabel(app.t("Stack", "Pilha"), note: app.t("state and symbol; top is on the right", "estado e símbolo; o topo fica à direita"))
                    FlowLayout(spacing: 4) {
                        ForEach(Array(current.stack.enumerated()), id: \.offset) { i, entry in
                            StackSymbolChip(
                                symbol: entry.sym,
                                kind: entry.sym.map { GrammarSymbol.kind($0, nonterminal: lr.nonterminals.contains($0)) } ?? "eof",
                                state: entry.state,
                                isTop: i == current.stack.count - 1
                            )
                        }
                    }
                    .frame(minHeight: 40 * scale, alignment: .topLeading)
                }
            }
            pathPanel(current, after: trace.steps.indices.contains(step + 1) ? trace.steps[step + 1] : nil)
            let trees = treesPanel(current, forest: forest)
            let items = itemsPanel(lr, state: current.state)
            let tables = tablesPanel(lr, step: current)
            // With enough width, the tree, the items and the tables are visible at the same time. A
            // long input's tree prefers the whole line.
            if room >= 880, forest.width <= room - Self.tablesWidth - Self.itemsWidth - 52 {
                HStack(alignment: .top, spacing: 14) {
                    trees
                    items.frame(width: Self.itemsWidth * scale)
                    tables.fixedSize(horizontal: true, vertical: false)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                // Tables first, next to the step: the forest starts empty and reserves room for the
                // largest one.
                if room >= Self.tablesWidth + Self.itemsWidth + 14 {
                    HStack(alignment: .top, spacing: 14) {
                        items
                        tables.fixedSize(horizontal: true, vertical: false)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    tables
                    items
                }
                trees
            }
        }
    }

    /// The width of the tables panel and the minimum width of the items panel, at the usual size.
    private static let tablesWidth: CGFloat = 410
    private static let itemsWidth: CGFloat = 170

    /// The stack is a path in the automaton: a shift moves one edge, a reduce goes back as many as
    /// the rule has symbols and moves one on the nonterminal.
    private func pathPanel(_ current: LRStep, after: LRStep?) -> some View {
        let path = current.stack.map(\.state)
        let reduces = current.type == .reduce && after != nil
        let base = max((after?.stack.count ?? 0) - 2, 0)
        let undone = reduces ? Array(path.dropFirst(base)) : []
        let note = if reduces, let top = after?.stack.last {
            app.t(
                "dotted: \(undone.count - 1) back to \(path[base]); then \(top.sym ?? "") leads to \(top.state)",
                "pontilhado: \(undone.count - 1) para trás, até o \(path[base]); depois, \(top.sym ?? "") leva ao \(top.state)"
            )
        } else {
            app.t("the stack is the lit path", "a pilha é o caminho aceso")
        }
        return DemoPanel {
            PanelLabel(app.t("Path in the automaton", "Caminho no autômato"), note: note)
            ExpressionAutomaton(
                ExpressionAutomaton.table.automaton, edges: ExpressionAutomaton.table.automaton.edges, path: path, undone: undone,
                active: path.last, numbersOnly: true
            )
            .motionSafeAnimation(.smooth(duration: 0.4), value: step)
        }
    }

    private func treesPanel(_ current: LRStep, forest: CGSize) -> some View {
        DemoPanel {
            PanelLabel(app.t("Trees on stack", "Árvores na pilha"), note: app.t("one per stacked symbol", "uma por símbolo empilhado"))
            TreeView(
                roots: current.roots,
                fresh: Set([current.fresh?.id].compactMap { $0 }),
                name: app.t("Trees on stack", "Árvores na pilha"),
                empty: app.t("empty stack: no stacked symbols", "pilha vazia: nenhum símbolo empilhado"),
                reserving: forest
            )
        }
    }

    private func itemsPanel(_ lr: SLRTables, state: Int) -> some View {
        DemoPanel {
            PanelLabel(app.t("Items of state \(state)", "Itens do estado \(state)"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(lr.states[state], id: \.self) { item in
                    Text(itemText(lr, item))
                }
            }
            // Room for the largest state, so the rules don't move up and down at each step.
            .frame(minHeight: CGFloat(lr.states.map(\.count).max() ?? 0) * 19 * scale, alignment: .topLeading)
            PanelLabel(app.t("Rules", "Regras"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(1..<lr.rules.count, id: \.self) { i in
                    Text("\(i). \(lr.rules[i].text)")
                }
            }
            .font(.system(size: 12 * scale, design: .monospaced))
            .foregroundStyle(Theme.prose)
        }
    }

    /// "A → α • β", with the dot highlighted and the complete item in the reduce color.
    private func itemText(_ lr: SLRTables, _ item: SLRTables.Item) -> AttributedString {
        let rule = lr.rules[item.rule]
        var rhs = rule.rhs
        rhs.insert("•", at: item.dot)
        let complete = lr.isComplete(item)
        var text = AttributedString("\(rule.lhs) → \(rhs.joined(separator: " "))")
        text.foregroundColor = complete ? TokenPalette.op : Theme.text
        text.font = .system(size: 12 * scale, weight: complete ? .semibold : .regular, design: .monospaced)
        if let dot = text.range(of: "•") {
            text[dot].foregroundColor = Theme.link
            text[dot].font = .system(size: 12 * scale, weight: .heavy, design: .monospaced)
        }
        return text
    }

    private func tablesPanel(_ lr: SLRTables, step: LRStep) -> some View {
        DemoPanel {
            PanelLabel(app.t("Tables", "Tabelas"), note: app.t("row: top state · column: next token", "linha: estado no topo · coluna: próximo token"))
            LRTableGrid(tables: lr, cell: step.cell, gotoCell: step.gotoCell).scrollingTable()
        }
    }
}

/// ACTION and GOTO side by side, one row per state. The looked-up ACTION cell is filled; the GOTO
/// one used after a reduce is tinted.
private struct LRTableGrid: View {
    @Environment(CourseModel.self) private var app
    let tables: SLRTables
    let cell: ParseTableCell<Int>
    let gotoCell: ParseTableCell<Int>?

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                ParseTableCellView(text: "ACTION", tone: .group)
                    .gridCellColumns(tables.terminals.count)
                ParseTableCellView(text: "GOTO", tone: .group)
                    .gridCellColumns(tables.nonterminals.count)
            }
            GridRow {
                ParseTableCellView(text: app.t("state", "estado"), tone: .header)
                ForEach(tables.terminals + tables.nonterminals, id: \.self) {
                    ParseTableCellView(text: $0, tone: .header)
                }
            }
            ForEach(tables.states.indices, id: \.self) { s in
                GridRow {
                    ParseTableCellView(text: "\(s)", tone: cell.row == s ? .axis : .header)
                    ForEach(tables.terminals, id: \.self) { t in
                        actionCell(s, t)
                    }
                    ForEach(tables.nonterminals, id: \.self) { nt in
                        let target = tables.goto[s][nt]
                        ParseTableCellView(
                            text: target.map(String.init) ?? "·",
                            tone: gotoCell == ParseTableCell(row: s, column: nt) ? .warm : target == nil ? .empty : .body,
                            color: TokenPalette.nonterminal
                        )
                    }
                }
            }
        }
        .fixedSize()
        .motionSafeAnimation(.easeOut(duration: 0.15), value: cell)
    }

    private func actionCell(_ s: Int, _ t: String) -> ParseTableCellView {
        let action = tables.action[s][t]
        let hot = cell == ParseTableCell(row: s, column: t)
        let color: Color = switch action?.type {
        case .shift: TokenPalette.identifier
        case .reduce: TokenPalette.op
        case .accept: Theme.pass
        case nil: Theme.text
        }
        return ParseTableCellView(
            text: action?.label ?? "·",
            tone: hot ? .hot : action == nil ? .empty : .body,
            color: color,
            bold: action?.type == .accept
        )
    }
}
