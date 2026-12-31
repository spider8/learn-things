import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The LL(1) table of four grammars, filled production by production, with the sets that overlap in
/// each two-entry cell and the button that rewrites the grammar.
struct LL1ConflictFigure: View {
    enum Example: CaseIterable { case expression, prefix, danglingElse }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var example = Example.expression
    /// The rewritten grammar or, in the else, the cell resolved by hand.
    @State var fixed = false
    @State var step = 0
    @State private var picked: LL1Analysis.Conflict?

    private static let studies: [Example: [LL1Analysis]] = [
        .expression: [LL1Analysis(.expression), LL1Analysis(.rightRecursiveExpression)],
        .prefix: [LL1Analysis(.commonPrefix), LL1Analysis(ContextFreeGrammar.commonPrefix.leftFactored())],
        .danglingElse: [LL1Analysis(.danglingElse), LL1Analysis(.danglingElse)],
    ]

    var body: some View {
        let study = Self.studies[example]![fixed ? 1 : 0]
        let count = study.grammar.rules.count
        let current = min(photographed ?? step, count)
        let conflict = current == count ? picked ?? study.conflicts.first : nil
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Grammar", "Gramática"), selection: $example, options: [
                (.expression, app.t("left recursion", "recursão à esquerda")), (.prefix, app.t("common prefix", "prefixo comum")),
                (.danglingElse, app.t("dangling else", "else pendente")),
            ])
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: count + 1,
                message: message(study, current, conflict), kind: current < count ? .other : study.conflicts.isEmpty || fixed ? .accept : .error,
                reserving: (0...count).map { message(study, $0, $0 == count ? study.conflicts.first : nil) }
            )
            AdaptiveStack(horizontal: room >= 640, spacing: 26) {
                RuleList(grammar: study.grammar, active: current < count ? current : nil)
                VStack(alignment: .leading, spacing: 18) {
                    table(study, current, conflict)
                    strips(study, current, conflict)
                }
            }
            .frame(maxWidth: .infinity)
            .motionSafeAnimation(.easeOut(duration: 0.25), value: current)
            .motionSafeAnimation(.smooth(duration: 0.35), value: fixed)
            Button(fixed ? app.t("Back to the original", "Voltar à original") : action) {
                fixed.toggle()
                picked = nil
                step = Self.studies[example]![fixed ? 1 : 0].grammar.rules.count
            }
            .controlSize(.demo(scale))
            .frame(maxWidth: .infinity)
        }
        .onChange(of: example) { step = 0; fixed = false; picked = nil }
    }

    private var action: String {
        switch example {
        case .expression: app.t("Remove the left recursion", "Tirar a recursão à esquerda")
        case .prefix: app.t("Factor out the prefix", "Fatorar o prefixo")
        case .danglingElse: app.t("Pick “else S” by hand", "Escolher “else S” à mão")
        }
    }

    private func table(_ study: LL1Analysis, _ current: Int, _ conflict: LL1Analysis.Conflict?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(app.t("table M", "tabela M"))
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ParseTableCellView(text: "", tone: .header)
                    ForEach(study.sets.terminals, id: \.self) { ParseTableCellView(text: $0, tone: .header) }
                }
                ForEach(study.grammar.nonterminals, id: \.self) { row in
                    GridRow {
                        ParseTableCellView(text: row, tone: .axis)
                        ForEach(study.sets.terminals, id: \.self) { column in
                            let all = study.cells[row]?[column] ?? []
                            // Choosing by hand means erasing the cell's other productions.
                            let kept = example == .danglingElse && fixed && all.count > 1 ? [all[0]] : all
                            let rules = kept.filter { $0 <= current }
                            let mine = study.conflicts.first { $0.row == row && $0.column == column }
                            let clash = rules.count > 1
                            let drawn = ParseTableCellView(
                                text: rules.isEmpty ? "·" : rules.map { "\($0 + 1)" }.joined(separator: ", "),
                                tone: rules.isEmpty ? .empty : clash ? .clash : rules.contains(current) ? .warm : .body, color: Theme.link
                            )
                            Group {
                                if clash, current == study.grammar.rules.count {
                                    Button { picked = mine } label: {
                                        drawn.overlay { if mine == conflict { Rectangle().strokeBorder(Theme.fail, lineWidth: 2) } }
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    drawn
                                }
                            }
                            .accessibilityLabel("[\(row), \(column)]: \(rules.map { study.grammar.rules[$0].text }.joined(separator: "; "))")
                        }
                    }
                }
            }
            .fixedSize()
            .scrollingTable()
        }
    }

    /// The sets that decide the columns, one per line, aligned token by token.
    @ViewBuilder
    private func strips(_ study: LL1Analysis, _ current: Int, _ conflict: LL1Analysis.Conflict?) -> some View {
        let lines = conflict.map { lines(study, $0) } ?? (current < study.grammar.rules.count ? lines(study, current) : [])
        let side = 24 * min(scale, 1.4)
        VStack(alignment: .leading, spacing: 6) {
            LabelText(conflict == nil ? app.t("where the columns come from", "de onde vêm as colunas") : app.t("where they overlap", "onde se cruzam"))
            Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    Text("FIRST(num E')").hidden()
                    ForEach(study.sets.terminals, id: \.self) { name in
                        Text(name).foregroundStyle(conflict?.column == name ? Theme.fail : KindColor.of(SymbolKind.of(name))).frame(minWidth: side).gridColumnAlignment(.center)
                    }
                }
                ForEach(lines, id: \.name) { line in
                    GridRow {
                        // The name speaks for the row: a label on the `GridRow` would be read once per dot.
                        Text(line.name).foregroundStyle(Theme.text)
                            .accessibilityLabel("\(line.name): \(study.sets.ordered(line.tokens).joined(separator: " "))")
                        ForEach(study.sets.terminals, id: \.self) { token in
                            let inside = line.tokens.contains(token), clash = conflict?.column == token
                            Circle()
                                .fill(inside ? clash ? Theme.fail : Theme.link : Theme.fill)
                                .frame(width: side * 0.62, height: side * 0.62)
                                .frame(minWidth: side, minHeight: side)
                                .background { if clash { Rectangle().fill(Theme.failWash).padding(.vertical, -2) } }
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            .font(.system(size: 12.5 * min(scale, 1.4), weight: .semibold, design: .monospaced))
            .fixedSize()
            // Room for three lines: the common prefix is the largest case.
            .frame(minHeight: side * 4.6, alignment: .topLeading)
        }
    }

    private struct Line { let name: String; let tokens: Set<String> }

    private func lines(_ study: LL1Analysis, _ r: Int) -> [Line] {
        let rule = study.grammar.rules[r], begins = study.sets.first(of: rule.rhs)
        let own = Line(name: "FIRST(\(rule.rhsText))", tokens: begins.terminals)
        return begins.vanishes ? [own, Line(name: "FOLLOW(\(rule.lhs))", tokens: study.sets.follow[rule.lhs]!)] : [own]
    }

    private func lines(_ study: LL1Analysis, _ conflict: LL1Analysis.Conflict) -> [Line] {
        conflict.rules.map { r in
            let own = lines(study, r)
            return own[0].tokens.contains(conflict.column) ? own[0] : own.last!
        }
    }

    private func message(_ study: LL1Analysis, _ current: Int, _ conflict: LL1Analysis.Conflict?) -> String {
        guard current == study.grammar.rules.count else {
            let rule = study.grammar.rules[current], vanishes = study.sets.first(of: rule.rhs).vanishes
            let columns = "<code>" + study.columns(of: current).joined(separator: " ") + "</code>"
            return vanishes
                ? app.t("Rule \(current + 1) can vanish, so it also goes in the columns of FOLLOW(\(rule.lhs)): \(columns).", "A regra \(current + 1) pode sumir, então entra também nas colunas de FOLLOW(\(rule.lhs)): \(columns).")
                : app.t("Rule \(current + 1) goes in row \(rule.lhs), in the columns of FIRST(\(rule.rhsText)): \(columns).", "A regra \(current + 1) entra na linha \(rule.lhs), nas colunas de FIRST(\(rule.rhsText)): \(columns).")
        }
        if example == .danglingElse, fixed {
            return app.t(
                "The cell was decided by hand: on <code>else</code>, take it. The parser works, and the grammar is still ambiguous.",
                "A célula foi decidida à mão: se vier <code>else</code>, consome. O parser funciona, e a gramática continua ambígua.")
        }
        guard let conflict else {
            return app.t("At most one production per cell: this grammar is LL(1).", "No máximo uma produção por célula: esta gramática é LL(1).")
        }
        let cell = "<code>[\(conflict.row), \(conflict.column)]</code>", rules = conflict.rules.map { "\($0 + 1)" }
        let list = rules.dropLast().joined(separator: ", ") + app.t(" and ", " e ") + rules.last!
        let total = study.conflicts.count
        let sum = app.t(" \(total == 1 ? "It’s the only cell" : "There are \(total) cells") like this.", " \(total == 1 ? "É a única célula" : "São \(total) células") assim.")
        return (conflict.kind == .firstFirst
            ? app.t("FIRST/FIRST conflict in \(cell): productions \(list) can all start with <code>\(conflict.column)</code>.", "Conflito FIRST/FIRST em \(cell): as produções \(list) podem começar por <code>\(conflict.column)</code>.")
            : app.t("FIRST/FOLLOW conflict in \(cell): <code>\(conflict.column)</code> starts one production and can also come after the one that vanishes.", "Conflito FIRST/FOLLOW em \(cell): <code>\(conflict.column)</code> começa uma produção e também pode vir depois da que some.")) + sum
    }
}
