import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// FIRST and FOLLOW computed until nothing changes: the current rule, the cell that lights up and
/// the path each terminal took to get there.
struct FirstFollowFigure: View {
    enum Example: CaseIterable { case expression, list, danglingElse }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var example = Example.expression
    @State var step = 0
    @State var traced: FirstFollow.Fact?

    var body: some View {
        let study = Study.all[example]!
        let current = min(photographed ?? step, study.steps.count - 1)
        let shown = study.steps[current]
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Grammar", "Gramática"), selection: $example, options: [
                (.expression, app.t("expressions", "expressões")), (.list, app.t("lists", "listas")), (.danglingElse, app.t("if and else", "if e else")),
            ])
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: study.steps.count,
                message: traced.map { trail(study.sets, $0) } ?? message(study, shown),
                kind: shown.closes && shown.added == 0 ? .accept : .other,
                reserving: study.steps.map { message(study, $0) }
            )
            HStack(spacing: 10) {
                passes(study, current)
                Spacer(minLength: 0)
                Button(app.t("Whole pass", "Passada inteira")) {
                    step = study.steps.indices.first { $0 > current && study.steps[$0].closes } ?? current
                }
                .controlSize(.demo(scale))
                .disabled(current == study.steps.count - 1)
            }
            tables(study, current)
            Text(app.t("The number in a cell is the pass in which it lit up.", "O número na célula é a passada em que ela acendeu."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity)
        }
        .onChange(of: example) { step = 0; traced = nil }
        .onChange(of: step) { traced = nil }
    }

    /// Which pass each set is on.
    private func passes(_ study: Study, _ current: Int) -> some View {
        let now = study.steps[current]
        return FlowLayout(spacing: 14) {
            ForEach([false, true], id: \.self) { follow in
                let count = follow ? study.sets.followPasses : study.sets.firstPasses
                HStack(spacing: 5) {
                    LabelText(follow ? "FOLLOW" : "FIRST")
                    ForEach(1...count, id: \.self) { pass in
                        let here = now.follow == follow && max(now.pass, 1) == pass
                        let gone = follow == now.follow ? pass < now.pass : !follow
                        Text("\(pass)")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                            .foregroundStyle(here ? Theme.onLink : gone ? Theme.link : Theme.secondary)
                            .frame(width: 20 * min(scale, 1.4), height: 20 * min(scale, 1.4))
                            .background(here ? Theme.link : gone ? Theme.link.opacity(0.18) : Theme.fill, in: Circle())
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(follow ? "FOLLOW" : "FIRST"): \(app.language.many(count, "pass", "passes", "passada", "passadas"))")
            }
        }
    }

    private func tables(_ study: Study, _ current: Int) -> some View {
        let sets = study.sets, now = study.steps[current]
        let lit = Dictionary(uniqueKeysWithValues: study.steps[...current].compactMap(\.event).map { ($0.fact, $0.pass) })
        let path = (traced ?? now.event?.fact).map { sets.path(to: $0) } ?? []
        let links = traced == nil ? path.prefix(2).map(\.fact) : path.map(\.fact)
        let side = room >= 660
        return AdaptiveStack(horizontal: side, spacing: side ? 22 : 16) {
            RuleList(grammar: sets.grammar, active: (traced == nil ? now.event : path.last)?.reason.rule, marks: marks(sets, traced == nil ? now.event : path.last))
            SetTable(title: "FIRST", rows: sets.grammar.nonterminals, columns: sets.grammar.terminals + ["ε"], fact: { $1 == "ε" ? .nullable($0) : .first($0, $1) }, lit: lit, fresh: now.event?.fact, traced: $traced)
            SetTable(title: "FOLLOW", rows: sets.grammar.nonterminals, columns: sets.terminals, fact: { .follow($0, $1) }, lit: lit, fresh: now.event?.fact, traced: $traced)
        }
        .overlayPreferenceValue(CellAnchors.self) { anchors in
            GeometryReader { proxy in
                ForEach(Array(zip(links.dropFirst(), links)), id: \.0) { source, target in
                    if let from = anchors[source], let to = anchors[target] {
                        Trail(from: proxy[from], to: proxy[to])
                    }
                }
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .motionSafeAnimation(.easeOut(duration: 0.25), value: current)
        .motionSafeAnimation(.easeOut(duration: 0.25), value: traced)
    }

    /// The rule's symbols that explain the fact: -1 is the left-hand side.
    private func marks(_ sets: FirstFollow, _ event: FirstFollow.Event?) -> Set<Int> {
        guard let event, let r = event.reason.rule else { return [] }
        let rhs = sets.grammar.rules[r].rhs
        var marks: Set<Int> = []
        switch event.reason {
        case .terminal(_, let at), .first(_, let at): marks.insert(at)
        case .parent: marks.insert(-1)
        case .vanishes, .start: break
        }
        switch event.fact {
        case .first, .nullable: marks.insert(-1)
        case .follow(let name, _): if let at = rhs.firstIndex(of: name) { marks.insert(at) }
        }
        return marks
    }

    // MARK: As frases

    private func message(_ study: Study, _ step: Study.Step) -> String {
        let name = step.follow ? "FOLLOW" : "FIRST"
        if let idle = step.idle { return opening(study.sets, idle) }
        guard let event = step.event else {
            if step.added == 0 {
                return app.t(
                    "Pass \(step.pass) of \(name) went through every rule and nothing new came in. \(name) is done.",
                    "A passada \(step.pass) do \(name) percorreu todas as regras e nada novo entrou. O \(name) está pronto.")
            }
            return app.t(
                "End of pass \(step.pass) of \(name): \(step.added) came in, so another pass is needed.",
                "Fim da passada \(step.pass) do \(name): \(step.added == 1 ? "entrou 1" : "entraram \(step.added)"), então é preciso mais uma.")
        }
        return why(study.sets, event)
    }

    /// Why the figure doesn't stop at every rule: the ones that light nothing up are skipped.
    private func opening(_ sets: FirstFollow, _ idle: [Int]) -> String {
        let start = app.t(
            "Each pass applies the rules from top to bottom, and the figure stops at the ones that light a cell.",
            "Cada passada aplica as regras de cima para baixo, e a figura para nas que acendem uma célula.")
        guard !idle.isEmpty else { return start }
        let numbers = idle.map { "\($0 + 1)" }
        let list = numbers.count == 1 ? numbers[0] : numbers.dropLast().joined(separator: ", ") + app.t(" and ", " e ") + numbers.last!
        return start + " " + (idle.count == 1
            ? app.t("In the first pass, rule \(list) adds nothing: the FIRST it would copy is still empty.", "Na primeira, a regra \(list) não acrescenta nada: o FIRST que ela copiaria ainda está vazio.")
            : app.t("In the first pass, rules \(list) add nothing: the FIRST each would copy is still empty.", "Na primeira, as regras \(list) não acrescentam nada: o FIRST que cada uma copiaria ainda está vazio."))
    }

    private func why(_ sets: FirstFollow, _ event: FirstFollow.Event) -> String {
        guard let r = event.reason.rule else {
            return app.t("<code>\(sets.grammar.start)</code> is the start symbol: after it comes the end of the input, <code>$</code>.", "<code>\(sets.grammar.start)</code> é o símbolo inicial: depois dele vem o fim da entrada, <code>$</code>.")
        }
        let rule = sets.grammar.rules[r], text = "<code>\(rule.text)</code>"
        switch (event.fact, event.reason) {
        case (.nullable(let name), _):
            return rule.rhs.isEmpty
                ? app.t("\(text): the right side is empty, so <code>\(name)</code> can vanish. It’s nullable.", "\(text): o lado direito é vazio, então <code>\(name)</code> pode sumir. É anulável.")
                : app.t("\(text): everything on the right can vanish, so <code>\(name)</code> can too.", "\(text): tudo à direita pode sumir, então <code>\(name)</code> também pode.")
        case (.first(let name, let token), .terminal):
            return app.t("\(text) starts with the terminal <code>\(token)</code>, which goes into FIRST(\(name)).", "\(text) começa pelo terminal <code>\(token)</code>, que entra em FIRST(\(name)).")
        case (.first(let name, let token), .first(_, let at)):
            return app.t("\(text) starts with <code>\(rule.rhs[at])</code>, so FIRST(\(rule.rhs[at])) goes into FIRST(\(name)): now <code>\(token)</code>.", "\(text) começa por <code>\(rule.rhs[at])</code>, então FIRST(\(rule.rhs[at])) entra em FIRST(\(name)): agora, <code>\(token)</code>.")
        case (.follow(let name, let token), .terminal):
            return app.t("In \(text), right after <code>\(name)</code> comes <code>\(token)</code>, which goes into FOLLOW(\(name)).", "Em \(text), logo depois de <code>\(name)</code> vem <code>\(token)</code>, que entra em FOLLOW(\(name)).")
        case (.follow(let name, let token), .first(_, let at)):
            return app.t("In \(text), after <code>\(name)</code> comes <code>\(rule.rhs[at])</code>, so FIRST(\(rule.rhs[at])) goes into FOLLOW(\(name)): <code>\(token)</code>.", "Em \(text), depois de <code>\(name)</code> vem <code>\(rule.rhs[at])</code>, então FIRST(\(rule.rhs[at])) entra em FOLLOW(\(name)): <code>\(token)</code>.")
        case (.follow(let name, let token), _):
            let last = rule.rhs.last == name
            return last
                ? app.t("In \(text), <code>\(name)</code> is the last one: whatever follows <code>\(rule.lhs)</code> follows it too, now <code>\(token)</code>.", "Em \(text), <code>\(name)</code> é o último: o que vem depois de <code>\(rule.lhs)</code> vem depois dele também, agora <code>\(token)</code>.")
                : app.t("In \(text), what comes after <code>\(name)</code> can vanish: whatever follows <code>\(rule.lhs)</code> follows it too, now <code>\(token)</code>.", "Em \(text), o que vem depois de <code>\(name)</code> pode sumir: o que segue <code>\(rule.lhs)</code> também o segue, agora <code>\(token)</code>.")
        default: return ""
        }
    }

    /// A terminal's path, told from the clicked cell back to the rule where it was born.
    private func trail(_ sets: FirstFollow, _ fact: FirstFollow.Fact) -> String {
        let path = sets.path(to: fact)
        func name(_ fact: FirstFollow.Fact) -> String {
            switch fact {
            case .nullable(let name): app.t("“\(name) can vanish”", "“\(name) pode sumir”")
            case .first(let name, _): "FIRST(\(name))"
            case .follow(let name, _): "FOLLOW(\(name))"
            }
        }
        let token = switch fact { case .nullable: "ε"; case .first(_, let token), .follow(_, let token): token }
        let from = path.dropFirst().map { name($0.fact) }.joined(separator: app.t(", which got it from ", ", que recebeu de "))
        guard let origin = path.last?.reason.rule.map({ "<code>\(sets.grammar.rules[$0].text)</code>" }) else {
            // Only the end of input is born without a rule: it comes after the start symbol.
            let start = sets.grammar.start
            return from.isEmpty
                ? app.t("<code>\(token)</code> was born right here: \(start) is the start symbol, and the end of the input comes after it.", "<code>\(token)</code> nasceu aqui mesmo: \(start) é o símbolo inicial, e o fim da entrada vem depois dele.")
                : app.t("<code>\(token)</code> reached \(name(fact)) from \(from). It was born there because \(start) is the start symbol.", "<code>\(token)</code> chegou a \(name(fact)) vindo de \(from). Ele nasceu ali porque \(start) é o símbolo inicial.")
        }
        return from.isEmpty
            ? app.t("<code>\(token)</code> was born right here: \(name(fact)) got it from \(origin).", "<code>\(token)</code> nasceu aqui mesmo: \(name(fact)) recebeu de \(origin).")
            : app.t("<code>\(token)</code> reached \(name(fact)) from \(from), and was born in \(origin).", "<code>\(token)</code> chegou a \(name(fact)) vindo de \(from), e nasceu em \(origin).")
    }

    /// A grammar's sets and their step-by-step.
    struct Study {
        struct Step {
            let event: FirstFollow.Event?
            let follow: Bool
            let pass: Int
            var added = 0
            /// The rules that have nothing to copy in the first pass. Only in the opening step.
            var idle: [Int]?
            var closes: Bool { event == nil && idle == nil }
        }

        let sets: FirstFollow
        let steps: [Step]

        init(_ grammar: ContextFreeGrammar) {
            let sets = FirstFollow(grammar)
            self.sets = sets
            steps = [Step(event: nil, follow: false, pass: 1, idle: sets.idleFirstRules)] + [false, true].flatMap { follow -> [Step] in
                let events = follow ? sets.followEvents : sets.firstEvents
                return (0...(follow ? sets.followPasses : sets.firstPasses)).flatMap { pass -> [Step] in
                    let own = events.filter { $0.pass == pass }
                    return own.map { Step(event: $0, follow: follow, pass: pass) } + (pass == 0 ? [] : [Step(event: nil, follow: follow, pass: pass, added: own.count)])
                }
            }
        }

        static let all: [Example: Study] = [
            .expression: Study(.rightRecursiveExpression), .list: Study(.list), .danglingElse: Study(.danglingElse),
        ]
    }
}

/// Side by side or stacked, with the same children.
struct AdaptiveStack<Content: View>: View {
    let horizontal: Bool
    var spacing: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        let layout = horizontal ? AnyLayout(HStackLayout(alignment: .top, spacing: spacing)) : AnyLayout(VStackLayout(alignment: .center, spacing: spacing))
        layout { content }
    }
}

/// The numbered productions, with the current one highlighted and the symbols that matter in it marked.
struct RuleList: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let grammar: ContextFreeGrammar
    var active: Int?
    var marks: Set<Int> = []
    /// The number of the first one; in the LR tables rule 0 is the new symbol's.
    var first = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            LabelText(app.t("rules", "regras")).padding(.bottom, 3)
            ForEach(grammar.rules.indices, id: \.self) { r in
                let rule = grammar.rules[r], on = r == active
                HStack(spacing: 5) {
                    Text("\(r + first)").foregroundStyle(Theme.secondary).frame(minWidth: 12 * scale, alignment: .trailing)
                    symbol(rule.lhs, "nt", marked: on && marks.contains(-1))
                    Text("→").foregroundStyle(Theme.secondary)
                    ForEach(Array((rule.rhs.isEmpty ? ["ε"] : rule.rhs).enumerated()), id: \.offset) { i, name in
                        symbol(name, name == "ε" ? "eof" : grammar.kind(name), marked: on && marks.contains(i))
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(on ? Theme.link.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(r + first). \(rule.text)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .font(.system(size: 13 * min(scale, 1.4), weight: .medium, design: .monospaced))
        .fixedSize()
    }

    private func symbol(_ name: String, _ kind: String, marked: Bool) -> some View {
        Text(name)
            .foregroundStyle(KindColor.of(kind))
            .padding(.horizontal, 3)
            .overlay { if marked { RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.link, lineWidth: 1.6).padding(.vertical, -1) } }
    }
}

private struct CellAnchors: PreferenceKey {
    static let defaultValue: [FirstFollow.Fact: Anchor<CGRect>] = [:]
    static func reduce(value: inout [FirstFollow.Fact: Anchor<CGRect>], nextValue: () -> [FirstFollow.Fact: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// The sets as a grid: a row per nonterminal, a column per terminal, and in the highlighted cell
/// the pass in which it lit up.
private struct SetTable: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let rows: [String]
    let columns: [String]
    let fact: (String, String) -> FirstFollow.Fact
    let lit: [FirstFollow.Fact: Int]
    let fresh: FirstFollow.Fact?
    @Binding var traced: FirstFollow.Fact?

    var body: some View {
        let side = 27 * min(scale, 1.4)
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    ForEach(columns, id: \.self) { name in
                        Text(name).foregroundStyle(name == "ε" ? Theme.secondary : KindColor.of(SymbolKind.of(name))).fixedSize().frame(minWidth: side)
                    }
                }
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        Text(row).foregroundStyle(TokenPalette.nonterminal).fixedSize().gridColumnAlignment(.trailing).padding(.trailing, 3)
                        ForEach(columns, id: \.self) { column in cell(fact(row, column), row, column, side) }
                    }
                }
            }
            .font(.system(size: 13 * min(scale, 1.4), weight: .semibold, design: .monospaced))
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func cell(_ fact: FirstFollow.Fact, _ row: String, _ column: String, _ side: CGFloat) -> some View {
        let pass = lit[fact], now = fact == traced || traced == nil && fact == fresh
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return Button { traced = traced == fact ? nil : fact } label: {
            Text(pass.map(String.init) ?? "")
                .font(.system(size: 11 * min(scale, 1.4), weight: .bold, design: .monospaced))
                .foregroundStyle(now ? Theme.onLink : Theme.link)
                .frame(minWidth: side, maxWidth: .infinity, minHeight: side)
                .background(now && pass != nil ? Theme.link : pass != nil ? Theme.link.opacity(0.22) : Theme.fill, in: shape)
                .overlay(shape.strokeBorder(pass != nil ? Theme.link.opacity(0.6) : .clear))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(pass == nil)
        .anchorPreference(key: CellAnchors.self, value: .bounds) { [fact: $0] }
        .accessibilityLabel(pass == nil
            ? app.t("\(title) of \(row): no \(column)", "\(title) de \(row): sem \(column)")
            : app.t("\(title) of \(row): \(column), pass \(pass!)", "\(title) de \(row): \(column), passada \(pass!)"))
    }
}

/// The curved arrow from the cell the terminal came from to the cell it went into.
private struct Trail: View {
    let from: CGRect
    let to: CGRect

    var body: some View {
        ZStack {
            if abs(from.midX - to.midX) < 2 {
                // In the same column the curve leaves and arrives from the side, outside the cells
                // in between.
                let end = CGPoint(x: to.maxX + 1, y: to.midY)
                Path { path in
                    path.move(to: CGPoint(x: from.maxX, y: from.midY))
                    path.addQuadCurve(to: CGPoint(x: end.x + 5, y: end.y), control: CGPoint(x: from.maxX + 26, y: (from.midY + to.midY) / 2))
                }
                .stroke(TokenPalette.op, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                Path { path in
                    path.move(to: end)
                    path.addLine(to: CGPoint(x: end.x + 8, y: end.y - 4 - (from.midY < to.midY ? 2 : -2)))
                    path.addLine(to: CGPoint(x: end.x + 8, y: end.y + 4 - (from.midY < to.midY ? 2 : -2)))
                    path.closeSubpath()
                }
                .fill(TokenPalette.op)
            } else {
                let curve = EdgeCurve(from: from, to: to, bend: 12, round: false, labelAt: 0.5)
                curve.path(gap: .zero).stroke(TokenPalette.op, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                curve.head(size: 8.5).fill(TokenPalette.op)
            }
        }
        .transition(.opacity)
        .accessibilityHidden(true)
    }
}
