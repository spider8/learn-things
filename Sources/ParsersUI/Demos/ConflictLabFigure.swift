import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The shift/reduce conflict of `E → E + E | E * E | num`: first the learner decides, then the
/// precedence declarations decide for them.
struct ConflictLabFigure: View {
    enum Mode { case you, declared }

    @Environment(CourseModel.self) private var app
    @State var mode = Mode.you
    @State var source = "1 + 2 * 3"
    @State var choice: ConflictRun.Choice?
    @State var levels: [Precedence.Level] = []

    static let table = LRTable(.ambiguousExpression, method: .slr)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Who decides", "Quem decide"), selection: $mode, options: [
                (.you, app.t("You decide", "Você decide")), (.declared, app.t("The declarations decide", "As declarações decidem")),
            ])
            FlowLayout(spacing: 6) {
                ForEach(["1 + 2 * 3", "1 * 2 + 3", "1 + 2 + 3"], id: \.self) { example in
                    Button(example) { source = example; choice = nil }.buttonStyle(ChipStyle(selected: example == source))
                }
            }
            switch mode {
            case .you: ConflictByHand(table: Self.table, source: source, choice: $choice)
            case .declared: ConflictByDeclaration(table: Self.table, source: source, levels: $levels)
            }
        }
    }
}

// MARK: By hand

private struct ConflictByHand: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let table: LRTable
    let source: String
    @Binding var choice: ConflictRun.Choice?

    var body: some View {
        let tokens = arithmeticTokens(source)
        let waiting = ConflictRun(table, tokens: tokens, choices: [])
        let grammar = table.automaton.grammar
        if let question = waiting.question {
            let rule = grammar.rules[question.rule]
            let reduced = ConflictRun(table, tokens: tokens, choices: [.reduce]).tree!
            let shifted = ConflictRun(table, tokens: tokens, choices: [.shift]).tree!
            VStack(alignment: .leading, spacing: 14) {
                StepMessage(
                    html: message(question, rule, reduced, shifted), kind: .other,
                    reserving: [message(question, rule, reduced, shifted, as: .some(nil)), message(question, rule, reduced, shifted, as: .shift), message(question, rule, reduced, shifted, as: .reduce)]
                )
                Columns(split: .fraction(0.62), stacked: room < 620) {
                    DemoPanel {
                        PanelLabel(app.t("The stack in the automaton", "A pilha no autômato"), note: app.t("red: two actions fit", "vermelho: cabem duas ações"))
                        AmbiguousAutomaton(table: table, path: waiting.stack.map(\.state), clashing: [5, 6])
                    }
                    DemoPanel {
                        PanelLabel(app.t("Stack", "Pilha"))
                        FlowLayout(spacing: 4) {
                            ForEach(Array(waiting.stack.enumerated()), id: \.offset) { i, entry in
                                StackSymbolChip(symbol: entry.symbol, kind: entry.symbol.map(grammar.kind) ?? "eof", state: entry.state, isTop: i == waiting.stack.count - 1)
                            }
                        }
                        PanelLabel(app.t("Still to read", "Ainda por ler"))
                        FlowLayout(spacing: 6) {
                            ForEach(Array(tokens.enumerated().dropFirst(waiting.position)), id: \.offset) { i, token in
                                SymbolChip(text: token.text, kind: SymbolKind.of(token.symbol), strong: i == waiting.position)
                            }
                        }
                        PanelLabel(app.t("Cell [\(question.state), \(question.token)]", "Célula [\(question.state), \(question.token)]"))
                        Text("s\(question.shiftTo) / r\(question.rule)")
                            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                            .foregroundStyle(Theme.fail)
                    }
                }
                DuoPanels {
                    option(.reduce, app.t("Reduce by \(rule.text)", "Reduzir por \(rule.text)"), reduced, waiting)
                } trailing: {
                    option(.shift, app.t("Shift \(question.token)", "Empilhar \(question.token)"), shifted, waiting)
                }
            }
        }
    }

    @ViewBuilder
    private func option(_ mine: ConflictRun.Choice, _ title: String, _ tree: GuideTree, _ waiting: ConflictRun) -> some View {
        let taken = choice == mine
        VStack(spacing: 12) {
            Button(title) { choice = taken ? nil : mine }
                .buttonStyle(ChipStyle(selected: taken))
                .accessibilityAddTraits(taken ? .isSelected : [])
            // Before the choice, what's already on the stack; after it, the whole tree, in the same place.
            TreeView(roots: taken ? [tree] : waiting.stack.compactMap(\.tree), name: title, reserving: TreeView.size(of: [[tree], waiting.stack.compactMap(\.tree)]))
            Text(taken ? "\(tree.arithmeticText()) = \(tree.arithmeticValue ?? 0)" : " ")
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
        }
        .frame(maxWidth: .infinity)
    }

    private func message(_ question: ConflictRun.Question, _ rule: ProductionRule, _ reduced: GuideTree, _ shifted: GuideTree, as other: ConflictRun.Choice?? = nil) -> String {
        switch other ?? choice {
        case nil:
            return app.t(
                "The top of the stack is a whole <code>\(rule.rhsText)</code> and <code>\(question.token)</code> comes next. The grammar allows both actions. Which one?",
                "No topo da pilha há um <code>\(rule.rhsText)</code> inteiro, e vem <code>\(question.token)</code>. A gramática permite as duas ações. Qual delas?"
            )
        case .reduce:
            return app.t(
                "Reducing closes <code>\(rule.rhsText)</code> now, and what was already read becomes the left operand: \(reduced.arithmeticText()) = \(reduced.arithmeticValue ?? 0).",
                "Reduzir fecha <code>\(rule.rhsText)</code> agora, e o que já foi lido vira o operando esquerdo: \(reduced.arithmeticText()) = \(reduced.arithmeticValue ?? 0)."
            )
        case .shift:
            return app.t(
                "Shifting leaves the first operator waiting, and the second takes the operand in the middle: \(shifted.arithmeticText()) = \(shifted.arithmeticValue ?? 0).",
                "Empilhar deixa o primeiro operador esperando, e o segundo fica com o operando do meio: \(shifted.arithmeticText()) = \(shifted.arithmeticValue ?? 0)."
            )
        }
    }
}

/// The seven states of the ambiguous grammar. The two where two actions fit are the end of each operation.
private struct AmbiguousAutomaton: View {
    @Environment(\.textScale) private var scale
    let table: LRTable
    let path: [Int]
    let clashing: Set<Int>

    private static let spots = [
        CGPoint(x: 46, y: 118), CGPoint(x: 128, y: 118), CGPoint(x: 216, y: 118), CGPoint(x: 216, y: 34),
        CGPoint(x: 216, y: 202), CGPoint(x: 336, y: 34), CGPoint(x: 336, y: 202),
    ]
    private static let bends: [String: CGFloat] = ["0num": -46, "5+": 17, "3E": 17, "6*": 17, "4E": 17, "5*": 10, "6+": -10]
    private static let labels: [String: CGFloat] = ["5*": 0.3, "6+": 0.3, "0num": 0.4]

    var body: some View {
        let steps = Set(zip(path, path.dropFirst()).map { [$0, $1] })
        FitDiagram(natural: CGSize(width: 366, height: 238), readable: 0.86, upTo: scale * 1.2) { zoom in
            AutomatonGraph(
                nodes: Self.spots.indices.map { GraphNode(id: $0, center: Self.spots[$0], size: CGSize(width: 40, height: 40)) },
                edges: table.automaton.edges.map { edge in
                    let key = "\(edge.from)\(edge.symbol)"
                    return GraphEdge(
                        from: edge.from, to: edge.to, label: edge.symbol, bend: Self.bends[key] ?? 0, labelAt: Self.labels[key] ?? 0.5,
                        color: KindColor.of(table.automaton.grammar.kind(edge.symbol)), look: steps.contains([edge.from, edge.to]) ? .lit : .plain
                    )
                },
                zoom: zoom, active: path.last
            ) { node in
                StateDisc(name: "\(node.id)", lit: path.contains(node.id) || clashing.contains(node.id), tint: clashing.contains(node.id) ? Theme.fail : Theme.link, zoom: zoom)
            }
            .motionSafeAnimation(.smooth(duration: 0.45), value: path)
        }
    }
}

// MARK: With declarations

private struct ConflictByDeclaration: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let table: LRTable
    let source: String
    @Binding var levels: [Precedence.Level]
    @State private var chosen: LRTable.Conflict?

    private var grammar: ContextFreeGrammar { table.automaton.grammar }

    var body: some View {
        let declared = Precedence(levels)
        let waiting = ConflictRun(table, tokens: arithmeticTokens(source), choices: []).question
        let asked = chosen ?? table.conflicts.first { $0.state == waiting?.state && $0.token == waiting?.token }
        let left = table.conflicts.filter { verdict($0, declared) == .undecided }.count
        VStack(alignment: .leading, spacing: 14) {
            if let asked {
                StepMessage(html: sentence(asked, declared), kind: verdict(asked, declared) == .undecided ? .error : .other, reserving: sentences(asked))
            }
            Columns(stacked: room < 560) {
                DemoPanel {
                    PanelLabel(app.t("Declarations", "Declarações"), note: levels.count > 1 ? app.t("the last one binds tighter", "a última liga mais forte") : nil)
                    declarations
                }
                DemoPanel {
                    PanelLabel(app.t("The four cells", "As quatro células"), note: left == 0 ? app.t("no conflicts", "sem conflitos") : app.t("\(left) in conflict", "\(left) em conflito"))
                    cells(declared, asked)
                }
            }
            result(declared)
        }
        .onChange(of: source) { chosen = nil }
        .motionSafeAnimation(.smooth(duration: 0.35), value: levels)
    }

    private var declarations: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(levels.enumerated()), id: \.element.id) { i, level in
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal").foregroundStyle(Theme.secondary).accessibilityHidden(true)
                    Text("\(i + 1)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(Theme.secondary)
                    Menu("%" + level.associativity.rawValue) {
                        ForEach(Precedence.Associativity.allCases, id: \.self) { other in
                            Button("%" + other.rawValue) { levels[i].associativity = other }
                        }
                    }
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .fixedSize()
                    ForEach(level.tokens, id: \.self) { SymbolChip(text: "'\($0)'", kind: "op") }
                    Spacer(minLength: 0)
                    Button { levels.remove(at: i) } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.secondary)
                        .help(app.t("Remove", "Tirar"))
                        .accessibilityLabel(app.t("Remove \(level.text)", "Tirar \(level.text)"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
                .draggable(level.id)
                .dropDestination(for: String.self) { dropped, _ in
                    guard let from = levels.firstIndex(where: { $0.id == dropped.first }), from != i else { return false }
                    levels.move(fromOffsets: [from], toOffset: i > from ? i + 1 : i)
                    return true
                }
                .accessibilityElement(children: .contain)
            }
            FlowLayout(spacing: 6) {
                ForEach(["+", "*"].filter { token in !levels.contains { $0.tokens.contains(token) } }, id: \.self) { token in
                    Button("+ %left '\(token)'") { levels.append(.init(.left, [token])) }.buttonStyle(ChipStyle())
                        .accessibilityLabel(app.t("Declare %left \(token)", "Declarar %left \(token)"))
                }
                if levels.count == 2 {
                    Button(app.t("Swap the order", "Trocar a ordem")) { levels.reverse() }.buttonStyle(ChipStyle())
                    Button(app.t("Put on one line", "Pôr na mesma linha")) { levels = [.init(levels[0].associativity, levels.flatMap(\.tokens))] }.buttonStyle(ChipStyle())
                } else if let both = levels.first, both.tokens.count == 2 {
                    Button(app.t("Split into two lines", "Separar em duas linhas")) { levels = both.tokens.map { .init(both.associativity, [$0]) } }.buttonStyle(ChipStyle())
                }
            }
        }
        .frame(minHeight: 116 * scale, alignment: .topLeading)
    }

    private func cells(_ declared: Precedence, _ asked: LRTable.Conflict?) -> some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: app.t("on the stack", "na pilha"), tone: .header)
                ForEach(["+", "*"], id: \.self) { ParseTableCellView(text: app.t("next \($0)", "vem \($0)"), tone: .header) }
            }
            ForEach([5, 6], id: \.self) { state in
                GridRow {
                    ParseTableCellView(text: grammar.rules[state == 5 ? 1 : 2].rhsText, tone: .axis)
                    ForEach(table.conflicts.filter { $0.state == state }, id: \.self) { conflict in
                        let answer = verdict(conflict, declared)
                        Button { chosen = conflict } label: {
                            ParseTableCellView(
                                text: label(answer, conflict), tone: answer == .undecided ? .clash : .body,
                                color: answer == .shift ? Theme.link : answer == .error ? Theme.fail : TokenPalette.number, bold: true
                            )
                            .overlay { if conflict == asked { Rectangle().strokeBorder(Theme.link, lineWidth: 2) } }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(grammar.rules[state == 5 ? 1 : 2].rhsText), \(conflict.token): \(label(answer, conflict))")
                    }
                }
            }
        }
        .fixedSize()
        .scrollingTable()
    }

    /// The tree that comes out with these declarations: the undecided cell shifts, as yacc does.
    @ViewBuilder
    private func result(_ declared: Precedence) -> some View {
        let tokens = arithmeticTokens(source)
        let question = ConflictRun(table, tokens: tokens, choices: []).question!
        let answer = declared.decide(reduce: grammar.rules[question.rule], orShift: question.token, in: grammar)
        let tree = answer == .error ? nil : ConflictRun(table, tokens: tokens, choices: [answer == .reduce ? .reduce : .shift]).tree
        let right = ConflictRun(table, tokens: tokens, choices: [source == "1 + 2 * 3" ? .shift : .reduce]).tree!
        let same = tree?.arithmeticText() == right.arithmeticText()
        VStack(spacing: 8) {
            TreeView(roots: tree.map { [$0] } ?? [], name: source, empty: app.t("no tree: the parser stops at the second operator", "sem árvore: o parser para no segundo operador"), reserving: TreeView.size(of: [[right]]))
            Text(tree.map { "\($0.arithmeticText()) = \($0.arithmeticValue ?? 0)" } ?? " ")
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            Text(same ? app.t("the reading of arithmetic", "a leitura da aritmética") : app.t("not the reading of arithmetic", "não é a leitura da aritmética"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(same ? Theme.pass : Theme.fail)
        }
        .frame(maxWidth: .infinity)
    }

    private func verdict(_ conflict: LRTable.Conflict, _ declared: Precedence) -> Precedence.Verdict {
        declared.decide(reduce: rule(conflict), orShift: conflict.token, in: grammar)
    }

    private func rule(_ conflict: LRTable.Conflict) -> ProductionRule {
        for case .reduce(let r) in conflict.actions { return grammar.rules[r] }
        preconditionFailure("conflito sem reduce")
    }

    private func label(_ verdict: Precedence.Verdict, _ conflict: LRTable.Conflict) -> String {
        switch verdict {
        case .shift: app.t("shift", "empilha")
        case .reduce: app.t("reduce", "reduz")
        case .error: app.t("error", "erro")
        case .undecided: conflict.actions.map(\.label).joined(separator: " / ")
        }
    }

    private func sentences(_ conflict: LRTable.Conflict) -> [String] {
        [[], [Precedence.Level(.left, ["+"])], [.init(.left, ["+"]), .init(.left, ["*"])], [.init(.nonassoc, ["+", "*"])]].map { sentence(conflict, Precedence($0)) }
    }

    /// The comparison yacc makes in the chosen cell.
    private func sentence(_ conflict: LRTable.Conflict, _ declared: Precedence) -> String {
        let rule = rule(conflict), own = Precedence.lastTerminal(of: rule, in: grammar)!, token = conflict.token
        let start = app.t("On the stack, <code>\(rule.rhsText)</code>; next comes <code>\(token)</code>. ", "Na pilha, <code>\(rule.rhsText)</code>; vem <code>\(token)</code>. ")
        guard let mine = declared.level(of: own), let theirs = declared.level(of: token) else {
            let missing = declared.level(of: own) == nil ? own : token
            return start + app.t(
                "<code>\(missing)</code> has no precedence, so there is nothing to compare: the conflict is reported, and yacc shifts.",
                "<code>\(missing)</code> não tem precedência, então não há o que comparar: o conflito é relatado, e o yacc empilha."
            )
        }
        if mine != theirs {
            return start + app.t(
                "The rule has the precedence of <code>\(own)</code>, level \(mine); the token has level \(theirs). ",
                "A regra tem a precedência de <code>\(own)</code>, nível \(mine); o token, nível \(theirs). "
            ) + (theirs > mine ? app.t("The token wins: <strong>shift</strong>.", "O token ganha: <strong>empilha</strong>.") : app.t("The rule wins: <strong>reduce</strong>.", "A regra ganha: <strong>reduz</strong>."))
        }
        let tie = app.t("Rule and token are on the same level, so associativity decides: ", "Regra e token estão no mesmo nível, então decide a associatividade: ")
        let ending = switch declared.levels[mine - 1].associativity {
        case .left: app.t("<code>%left</code> <strong>reduces</strong>.", "<code>%left</code> <strong>reduz</strong>.")
        case .right: app.t("<code>%right</code> <strong>shifts</strong>.", "<code>%right</code> <strong>empilha</strong>.")
        case .nonassoc: app.t("<code>%nonassoc</code> makes it a <strong>syntax error</strong>.", "<code>%nonassoc</code> faz disso um <strong>erro de sintaxe</strong>.")
        }
        return start + tie + ending
    }
}
