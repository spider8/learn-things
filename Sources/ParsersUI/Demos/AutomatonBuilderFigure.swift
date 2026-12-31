import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The LR(0) automaton of E/T/F: being born step by step, built by the learner or reading what's on
/// the stack.
struct AutomatonBuilderFigure: View {
    enum Mode: CaseIterable { case watch, build, read }

    @Environment(CourseModel.self) private var app
    @State var mode = Mode.watch

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("What to do", "O que fazer"), selection: $mode, options: Mode.allCases.map { ($0, title($0)) })
            switch mode {
            case .watch: WatchAutomaton(table: ExpressionAutomaton.table)
            case .build: BuildAutomaton(automaton: ExpressionAutomaton.table.automaton)
            case .read: ReadPrefix(automaton: ExpressionAutomaton.table.automaton)
            }
        }
    }

    private func title(_ mode: Mode) -> String {
        switch mode {
        case .watch: app.t("Watch it grow", "Ver crescer")
        case .build: app.t("Build it", "Montar")
        case .read: app.t("Read a stack", "Ler uma pilha")
        }
    }
}

// MARK: Step by step

private struct WatchAutomaton: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let table: LRTable

    private var automaton: LRAutomaton { table.automaton }

    var body: some View {
        let rounds = automaton.closureRounds(of: 0)
        let closing = rounds.count
        DemoSteps(messages(rounds)) { step in
            let count = max(step - closing + 1, 0)
            let known = automaton.edges.prefix(count)
            let edge = count > 0 && count <= automaton.edges.count ? automaton.edges[count - 1] : nil
            VStack(spacing: 14) {
                ExpressionAutomaton(automaton, edges: known, path: edge.map { [$0.from, $0.to] } ?? [], active: edge?.to ?? (count == 0 ? 0 : nil))
                Columns(stacked: room < 480) {
                    DemoPanel {
                        PanelLabel(app.t("State \(edge?.from ?? 0)", "Estado \(edge?.from ?? 0)"), note: edge.map { app.t("lit: waiting for \($0.symbol)", "acesos: esperam \($0.symbol)") })
                        ItemList(
                            automaton: automaton, state: edge?.from ?? 0, waiting: edge?.symbol,
                            visible: count == 0 ? rounds.prefix(step + 1).reduce(0) { $0 + $1.count } : nil
                        )
                    }
                    DemoPanel {
                        if let edge {
                            PanelLabel(app.t("State \(edge.to)", "Estado \(edge.to)"), note: edge.creates ? app.t("new", "novo") : app.t("already existed", "já existia"))
                            ItemList(automaton: automaton, state: edge.to)
                        } else {
                            PanelLabel(app.t("Where the symbol leads", "Para onde o símbolo leva"))
                            Text(count == 0 ? app.t("First the closure of state 0.", "Primeiro, o fecho do estado 0.") : app.t("Nothing left to open.", "Nada mais a abrir."))
                                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }
                TableRow(table: table, state: edge?.from ?? (count == 0 ? 0 : 11), known: Set(known), lit: edge?.symbol)
            }
        }
    }

    private func messages(_ rounds: [[LRAutomaton.Item]]) -> [StepText] {
        let grammar = automaton.grammar
        var texts = [StepText(app.t(
            "The first item: nothing read yet, a whole <code>E</code> expected.",
            "O primeiro item: nada foi lido, e espera-se um <code>E</code> inteiro."
        ))]
        for (round, previous) in zip(rounds.dropFirst(), rounds) {
            let name = grammar.rules[round[0].rule].lhs
            let waits = previous.first { automaton.expected(by: $0) == name }.map(automaton.text(of:)) ?? ""
            texts.append(StepText(app.t(
                "Closure: <code>\(waits)</code> waits for <code>\(name)</code>, so the start of each production of <code>\(name)</code> comes in too.",
                "Fecho: <code>\(waits)</code> espera <code>\(name)</code>, então entra também o começo de cada produção de <code>\(name)</code>."
            )))
        }
        for edge in automaton.edges {
            let count = automaton.states[edge.to].kernel.count
            let opening = app.t(
                "State \(edge.from), symbol <code>\(edge.symbol)</code>: \(count == 1 ? "one item was" : "\(count) items were") waiting for it, and the dot moves past it.",
                "Estado \(edge.from), símbolo <code>\(edge.symbol)</code>: \(count == 1 ? "um item o esperava" : "\(count) itens o esperavam"), e o ponto passa para depois dele."
            )
            let ending = edge.creates
                ? app.t("This set is new: <strong>state \(edge.to)</strong>.", "O conjunto é novo: <strong>estado \(edge.to)</strong>.")
                : edge.from == edge.to
                    ? app.t("It’s this very state: one more parenthesis opened changes nothing in what may come next.", "É o próprio estado: abrir mais um parêntese não muda o que pode vir a seguir.")
                    : app.t("That set already exists: the arrow goes back to state \(edge.to).", "Esse conjunto já existe: a seta volta ao estado \(edge.to).")
            texts.append(StepText(opening + " " + ending))
        }
        texts.append(StepText(automaton.ending(app.language), .accept))
        return texts
    }
}

/// A state's items: the kernel solid, the closure dimmed, and the ones waiting for the current symbol marked.
struct ItemList: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let automaton: LRAutomaton
    let state: Int
    var waiting: String?
    /// How many items are already in the closure; `nil` means all of them.
    var visible: Int?
    var picked: Set<LRAutomaton.Item> = []
    var wrong: LRAutomaton.Item?
    var pick: ((LRAutomaton.Item) -> Void)?

    var body: some View {
        let drawn = automaton.states[state]
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(drawn.items.enumerated()), id: \.element) { i, item in
                let core = drawn.kernel.contains(item)
                let marked = picked.contains(item) || waiting != nil && automaton.expected(by: item) == waiting
                let isWrong = item == wrong, shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                let row = HStack(spacing: 8) {
                    ItemText(automaton: automaton, item: item, size: min(13 * scale, 18), color: core || marked || isWrong ? Theme.text : Theme.secondary)
                    Spacer(minLength: 0)
                    if core {
                        Text(app.t("core", "miolo")).font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(isWrong ? Theme.fail.opacity(0.16) : marked ? Theme.link.opacity(0.2) : core ? Theme.fill : .clear, in: shape)
                .overlay(shape.strokeBorder(isWrong ? Theme.fail : .clear))
                .contentShape(Rectangle())
                .opacity(visible.map { i < $0 } ?? true ? 1 : 0)
                if let pick {
                    Button { pick(item) } label: { row }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(marked ? .isSelected : [])
                } else {
                    row
                }
            }
        }
    }
}

/// The row a state fills in ACTION and GOTO.
private struct TableRow: View {
    @Environment(CourseModel.self) private var app
    let table: LRTable
    let state: Int
    let known: Set<LRAutomaton.Edge>
    var lit: String?

    var body: some View {
        let names = table.automaton.grammar.nonterminals.dropFirst()
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: app.t("state", "estado"), tone: .header)
                ForEach(table.terminals + names, id: \.self) { ParseTableCellView(text: $0, tone: .header) }
            }
            GridRow {
                ParseTableCellView(text: "\(state)", tone: .axis)
                ForEach(table.terminals, id: \.self) { symbol in
                    let action = table.actions[state][symbol]?.first
                    cell(symbol, action?.label, shown: action.map { !$0.isShift || opened(symbol) } ?? false, color: action?.isShift == true ? Theme.link : TokenPalette.number)
                }
                ForEach(names, id: \.self) { symbol in
                    cell(symbol, table.automaton.target(of: state, on: symbol).map(String.init), shown: opened(symbol), color: TokenPalette.nonterminal)
                }
            }
        }
        .fixedSize()
        .scrollingTable()
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(app.t("Row \(state) of the ACTION and GOTO tables", "Linha \(state) das tabelas ACTION e GOTO"))
    }

    private func opened(_ symbol: String) -> Bool { known.contains { $0.from == state && $0.symbol == symbol } }

    private func cell(_ symbol: String, _ text: String?, shown: Bool, color: Color) -> some View {
        ParseTableCellView(text: shown ? text ?? "·" : "·", tone: !shown ? .empty : symbol == lit ? .warm : .body, color: color, bold: symbol == lit)
    }
}

// MARK: Build

private struct BuildAutomaton: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var draft: AutomatonDraft

    init(automaton: LRAutomaton) { _draft = State(initialValue: AutomatonDraft(automaton)) }

    private var automaton: LRAutomaton { draft.automaton }

    var body: some View {
        let state = draft.state, symbol = draft.symbol, known = draft.edges, reply = StepText(draft.reply(app.language))
        VStack(spacing: 14) {
            ExpressionAutomaton(automaton, edges: known, path: draft.landed == nil ? [] : known.last.map { [$0.from, $0.to] } ?? [], active: state) { draft.open($0) }
                .motionSafeAnimation(.smooth(duration: 0.45), value: known)
                .motionSafeAnimation(.smooth(duration: 0.45), value: state)
            // Next to the list being clicked: at the top of the figure, the reply ended up off
            // screen in a short window.
            StepMessage(html: reply.html, kind: reply.kind, reserving: Self.tallest(automaton, app.language))
            Columns(stacked: room < 480) {
                DemoPanel {
                    PanelLabel(app.t("State \(state)", "Estado \(state)"), note: symbol == nil ? nil : app.t("click the items that move", "clique nos itens que andam"))
                    ItemList(automaton: automaton, state: state, picked: draft.picked, wrong: draft.wrong, pick: symbol == nil ? nil : { draft.pick($0) })
                }
                DemoPanel {
                    PanelLabel(app.t("What it waits for", "O que ele espera"))
                    FlowLayout(spacing: 8) {
                        ForEach(automaton.edges.filter { $0.from == state }, id: \.self) { edge in
                            let done = known.contains(edge)
                            Button { draft.begin(edge.symbol) } label: {
                                HStack(spacing: 4) {
                                    SymbolChip(text: edge.symbol, kind: automaton.grammar.kind(edge.symbol), strong: symbol == edge.symbol)
                                    if done {
                                        Text("\(edge.to)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(done)
                            .accessibilityLabel(done ? app.t("\(edge.symbol), leads to state \(edge.to)", "\(edge.symbol), leva ao estado \(edge.to)") : edge.symbol)
                        }
                    }
                    if !automaton.edges.contains(where: { $0.from == state }) {
                        Text(app.t("None: the dot has reached the end. Here the parser reduces.", "Nenhum: o ponto chegou ao fim. Aqui o parser reduz."))
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    HStack {
                        Text(app.t("\(known.count) of \(automaton.edges.count) arrows", "\(known.count) de \(automaton.edges.count) setas"))
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                        Spacer(minLength: 8)
                        Button(app.t("Start over", "Recomeçar")) { draft = AutomatonDraft(automaton) }
                            .controlSize(.demo(scale))
                            .disabled(known.isEmpty)
                    }
                }
            }
        }
    }

    /// The replies close in height to the longest one; the closure one, which only comes out on the
    /// last arrow, has its own.
    private static func tallest(_ automaton: LRAutomaton, _ language: AppLanguage) -> [String] {
        var draft = AutomatonDraft(automaton)
        var seen = [draft.reply(language).html]
        draft.begin("num")
        seen.append(draft.reply(language).html)
        for item in automaton.states[0].items { draft.pick(item); seen.append(draft.reply(language).html) }
        return seen
    }
}

private extension StepText {
    init(_ reply: AutomatonDraft.Reply) {
        self.init(reply.html, reply.tone == .right ? .accept : reply.tone == .wrong ? .error : .other)
    }
}

// MARK: Read a stack

private struct ReadPrefix: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let automaton: LRAutomaton
    @State private var symbols = ["E", "+", "T", "*"]

    /// What fits in one line of the stack.
    private static let most = 8
    private static let examples = [["E", "+", "T", "*"], ["(", "(", "E", ")"], ["E", "T"], ["T", "*", "F"]]

    var body: some View {
        let walk = automaton.walk(symbols)
        VStack(alignment: .leading, spacing: 14) {
            let reading = StepText(automaton.reading(of: symbols, app.language))
            StepMessage(html: reading.html, kind: reading.kind, reserving: [["E", "T"], ["T", "*", "F"], ["E"]].map { automaton.reading(of: $0, app.language).html })
            FlowLayout(spacing: 6) {
                ForEach(Self.examples, id: \.self) { example in
                    Button(example.joined(separator: " ")) { symbols = example }.buttonStyle(ChipStyle(selected: example == symbols))
                }
            }
            HStack(spacing: 12) {
                FlowLayout(spacing: 6) {
                    ForEach(["E", "T", "F"] + automaton.grammar.terminals, id: \.self) { symbol in
                        Button { symbols.append(symbol) } label: { SymbolChip(text: symbol, kind: automaton.grammar.kind(symbol)) }
                            .buttonStyle(.plain)
                            .disabled(walk.stuckAt != nil || symbols.count >= Self.most)
                            .accessibilityLabel(app.t("Push \(symbol)", "Pôr \(symbol) na pilha"))
                    }
                }
                Button { symbols.removeLast() } label: { Image(systemName: "delete.left") }
                    .help(app.t("Take the last one off", "Tirar o último"))
                    .accessibilityLabel(app.t("Take the last one off", "Tirar o último"))
                    .controlSize(.demo(scale))
                    .disabled(symbols.isEmpty)
            }
            DemoPanel {
                PanelLabel(app.t("Stack", "Pilha"), note: symbols.count >= Self.most
                    ? app.t("up to \(Self.most) symbols here", "aqui, até \(Self.most) símbolos")
                    : app.t("state and symbol; top is on the right", "estado e símbolo; o topo fica à direita"))
                FlowLayout(spacing: 4) {
                    StackSymbolChip(symbol: nil, kind: "eof", state: 0, isTop: symbols.isEmpty)
                    ForEach(Array(symbols.enumerated()), id: \.offset) { i, symbol in
                        let lost = walk.stuckAt.map { i >= $0 } ?? false
                        StackSymbolChip(symbol: symbol, kind: lost ? "err" : automaton.grammar.kind(symbol), state: lost ? nil : walk.states[i + 1], isTop: i == symbols.count - 1)
                    }
                }
                .frame(minHeight: 34 * scale, alignment: .topLeading)
            }
            ExpressionAutomaton(
                automaton, edges: automaton.edges, path: walk.states, active: walk.states.last,
                activeColor: walk.stuckAt == nil ? Theme.link : Theme.fail
            )
            .motionSafeAnimation(.smooth(duration: 0.45), value: symbols)
        }
    }
}
