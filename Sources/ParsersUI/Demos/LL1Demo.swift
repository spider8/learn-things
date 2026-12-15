import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Parser LL(1), passo a passo": a pilha, a entrada, as produções aplicadas e a tabela de
/// análise com a célula consultada em cada passo.
struct LL1Demo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var source = "1 + 2 * 3"
    @State private var step = 0

    var body: some View {
        if let ll = app.engine.ll1Grammar() {
            content(ll)
        }
    }

    // O rastro de cada entrada fica no cache do motor: um passo do reprodutor só redesenha.
    private func content(_ ll: LL1Grammar) -> some View {
        let outcome = InputLimit.stepByStep.run(source, language: app.language) { try app.engine.ll1Trace($0) }
        return VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "1 + )"], label: app.t("LL(1) parser input", "Entrada do parser LL(1)"))
            switch outcome {
            case .success(let trace): steps(ll, trace)
            case .failure(let error): DemoFailure(message: error.message)
            }
        }
        .onChange(of: source) { step = 0 }
    }

    @ViewBuilder
    private func steps(_ ll: LL1Grammar, _ trace: StepTrace<LL1Step>) -> some View {
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        if let current {
            StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
            Columns(stacked: room < 520) {
                DemoPanel {
                    PanelLabel(app.t("Stack", "Pilha"), note: app.t("top is on the right", "o topo fica à direita"))
                    FlowLayout(spacing: 4) {
                        ForEach(Array(current.stack.enumerated()), id: \.offset) { i, symbol in
                            StackSymbolChip(
                                symbol: symbol,
                                kind: GrammarSymbol.kind(symbol, nonterminal: ll.isNonterminal(symbol)),
                                isTop: i == current.stack.count - 1
                            )
                        }
                    }
                    .frame(minHeight: 40 * scale, alignment: .topLeading)
                    PanelLabel(app.t("Input", "Entrada"))
                    TokenStrip(tokens: trace.tokens, position: current.pos, finished: current.type == .accept)
                }
                DemoPanel {
                    PanelLabel(app.t("Applied productions", "Produções aplicadas"), note: app.t("leftmost derivation", "derivação mais à esquerda"))
                    AppliedRules(rules: current.out.map { ll.rules[$0].text })
                }
            }
            // Antes de empilhar ou rolar, as células deixam o lado esquerdo da regra por conta do
            // cabeçalho da linha, que já o mostra.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    tablePanel(ll, cell: current.cell).fixedSize(horizontal: true, vertical: false)
                    firstFollowPanel(ll)
                }
                HStack(alignment: .top, spacing: 14) {
                    tablePanel(ll, cell: current.cell, compact: true).fixedSize(horizontal: true, vertical: false)
                    firstFollowPanel(ll)
                }
                VStack(alignment: .leading, spacing: 14) {
                    tablePanel(ll, cell: current.cell, compact: room < 600)
                    firstFollowPanel(ll)
                }
            }
        }
    }

    private func tablePanel(_ ll: LL1Grammar, cell: ParseTableCell<String>?, compact: Bool = false) -> some View {
        DemoPanel {
            PanelLabel(app.t("Parsing table", "Tabela de análise"), note: app.t("row: top of stack · column: next token", "linha: topo da pilha · coluna: próximo token"))
            LL1TableGrid(grammar: ll, cell: cell, compact: compact).scrollingTable()
        }
    }

    private func firstFollowPanel(_ ll: LL1Grammar) -> some View {
        DemoPanel {
            PanelLabel(app.t("FIRST and FOLLOW", "FIRST e FOLLOW"))
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ParseTableCellView(text: "", tone: .header)
                    ParseTableCellView(text: "FIRST", tone: .header)
                    ParseTableCellView(text: "FOLLOW", tone: .header)
                }
                ForEach(ll.nonterminals, id: \.self) { nt in
                    GridRow {
                        ParseTableCellView(text: nt, tone: .header)
                        ParseTableCellView(text: ll.firstText(nt))
                        ParseTableCellView(text: ll.followText(nt))
                    }
                }
            }
            .fixedSize()
            .padding(1)
        }
    }
}

/// A tabela LL(1): linha do não-terminal no topo da pilha, coluna do próximo token. A célula
/// consultada fica cheia e os seus cabeçalhos, tingidos.
private struct LL1TableGrid: View {
    let grammar: LL1Grammar
    let cell: ParseTableCell<String>?
    /// Só o lado direito da regra em cada célula.
    let compact: Bool

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                ForEach(grammar.terminals, id: \.self) { t in
                    ParseTableCellView(text: t, tone: cell?.column == t ? .axis : .header)
                }
            }
            ForEach(grammar.nonterminals, id: \.self) { nt in
                GridRow {
                    ParseTableCellView(text: nt, tone: cell?.row == nt ? .axis : .header)
                    ForEach(grammar.terminals, id: \.self) { t in
                        let rule = grammar.rule(at: nt, t)
                        let hot = cell == ParseTableCell(row: nt, column: t)
                        ParseTableCellView(
                            text: rule.map { compact ? $0.rhsText : "\(nt) → \($0.rhsText)" } ?? "·",
                            tone: hot ? .hot : rule == nil ? .empty : .body
                        )
                    }
                }
            }
        }
        .fixedSize()
        .motionSafeAnimation(.easeOut(duration: 0.15), value: cell)
    }
}

/// As regras já aplicadas, em linha; a mais recente em destaque.
private struct AppliedRules: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let rules: [String]

    var body: some View {
        Group {
            if rules.isEmpty {
                Text(app.t("none yet", "nenhuma ainda"))
                    .foregroundStyle(Theme.secondary)
            } else {
                FlowLayout(spacing: 14) {
                    ForEach(Array(rules.enumerated()), id: \.offset) { i, rule in
                        let last = i == rules.count - 1
                        Text(rule)
                            .fontWeight(last ? .semibold : .regular)
                            .foregroundStyle(last ? Theme.link : Theme.prose)
                    }
                }
            }
        }
        .font(.system(size: 12 * scale, design: .monospaced))
        .frame(maxWidth: .infinity, minHeight: 56 * scale, alignment: .topLeading)
    }
}
