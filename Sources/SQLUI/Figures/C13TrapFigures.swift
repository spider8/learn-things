import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 13: BETWEEN's end point, sampling by pages and the text that becomes a command.
enum C13TrapFigures: String, FigureGroup {
    case betweenHalfOpen = "between-half-open"
    case tableSample = "tablesample-pages"
    case injection = "injection-parse"

    var body: some View {
        switch self {
        case .betweenHalfOpen: MonthEdgeFigure()
        case .tableSample: TableSampleFigure()
        case .injection: InjectionFigure()
        }
    }
}

// MARK: The turn of the month

private struct MonthEdgeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var form = MonthEdge.Form.lastDay

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("End of the period", "Fim do período"), selection: $form, options: [
                (.lastDay, "'03-31'"), (.lastSecond, "'03-31 23:59:59'"), (.nextMonth, "'04-01'"), (.halfOpen, "< '04-01'"),
            ])
            LiveSQL("WHERE " + MonthEdge.condition(form), reserving: MonthEdge.Form.allCases.map { "WHERE " + MonthEdge.condition($0) })
            VStack(spacing: 4) {
                header
                ForEach(MonthEdge.orders) { row($0) }
            }
            .frame(maxWidth: 560 * scale.figureScale)
            FigureNote(note(form), reserving: MonthEdge.Form.allCases.map(note), lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .animation(.snappy, value: form)
    }

    private var font: Font { Theme.scaled(12, scale: scale, maxFactor: 1.35) }
    private var column: CGFloat { 58 * scale.figureScale }

    private var header: some View {
        HStack(spacing: 6) {
            Text(lang.t("orders around midnight", "pedidos em volta da meia-noite")).frame(maxWidth: .infinity, alignment: .leading)
            Text(lang.t("March", "março")).frame(width: column)
            Text(lang.t("April", "abril")).frame(width: column)
        }
        .font(font).foregroundStyle(Theme.secondary).padding(.horizontal, 10)
    }

    private func row(_ order: MonthEdge.Order) -> some View {
        let march = MonthEdge.inMarch(order, form), april = MonthEdge.inApril(order), wrong = march == april
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(when(order)).font(font.monospaced().weight(.semibold))
                Text(wrong ? (march ? lang.t("counted twice", "contado duas vezes") : lang.t("in no month", "em mês nenhum")) : order.number.map { lang.t("order \($0)", "pedido \($0)") } ?? lang.t("an imagined order", "um pedido imaginado"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35)).foregroundStyle(wrong ? AccessInk.wasted : Theme.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            mark(march, wrong)
            mark(april, wrong)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background((wrong ? AccessInk.wasted : AccessInk.table).opacity(wrong ? 0.13 : 0.06), in: shape)
        .overlay(shape.strokeBorder(wrong ? AccessInk.wasted : AccessInk.table.opacity(0.3), lineWidth: wrong ? 1.5 : 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(when(order)): March \(march ? "yes" : "no"), April \(april ? "yes" : "no")", "\(when(order)): março \(march ? "sim" : "não"), abril \(april ? "sim" : "não")"))
    }

    private func mark(_ on: Bool, _ wrong: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle.dotted").accessibilityRemoveTraits(.isSelected)
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.35))
            .foregroundStyle(on ? (wrong ? AccessInk.wasted : AccessInk.kept) : Theme.secondary)
            .frame(width: column)
    }

    private func when(_ order: MonthEdge.Order) -> String {
        let month = order.instant.dropFirst(5).prefix(2), day = order.instant.dropFirst(8).prefix(2), clock = String(order.instant.dropFirst(11))
        return lang == .en ? "\(month)-\(day) \(clock)" : "\(day)/\(month) \(clock.replacing(".", with: ","))"
    }

    private func note(_ form: MonthEdge.Form) -> String {
        switch form {
        case .lastDay:
            lang.t("The end of a `BETWEEN` is included, and `'2025-03-31'` is the **midnight that begins the 31st**. The whole day is left out, and the report shows 20 orders instead of 21.",
                   "A ponta do `BETWEEN` entra, e `'2025-03-31'` é a **meia-noite em que o dia 31 começa**. O dia inteiro fica de fora, e o relatório mostra 20 pedidos em vez de 21.")
        case .lastSecond:
            lang.t("With today's data the count is right, 21. **The last second is still missing**, because the column stores microseconds.",
                   "Com os dados de hoje a conta dá certo, 21. **Falta ainda o último segundo**, porque a coluna guarda microssegundos.")
        case .nextMonth:
            lang.t("Nothing is missing, but the midnight of April 1 is included in March and also begins April: **the same order in two reports**.",
                   "Não falta nada, mas a meia-noite de 1º de abril entra em março e também começa abril: **o mesmo pedido em dois relatórios**.")
        case .halfOpen:
            lang.t("The start is included, the end isn't. The end of one month is the start of the next, and **each instant belongs to exactly one**.",
                   "O começo entra, o fim não. O fim de um mês é o começo do outro, e **cada instante fica em exatamente um**.")
        }
    }
}

// MARK: The sample

private struct TableSampleFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var method = TableSample.Method.system
    @State private var percent = 1.0
    @State private var chosenSeed = 42.0
    @State private var width: CGFloat = 600

    private var seed: Int { photographed.map { [42, 7, 12][$0 % 3] } ?? Int(chosenSeed.rounded()) }

    var body: some View {
        let sample = TableSample(method, percent: percent, seed: seed), read = method == .system ? sample.pagesWithRows : TableSample.pages
        VStack(spacing: 14) {
            PickerRow {
                FigurePicker(label: lang.t("Method", "Método"), selection: $method, options: TableSample.Method.allCases.map { ($0, $0.rawValue) })
                NamedPicker(label: lang.t("Sample", "Amostra"), selection: $percent, options: [(0.5, lang.percent(0.5, digits: 1)), (1, lang.percent(1)), (5, lang.percent(5))])
            }
            LiveSQL("FROM access_log TABLESAMPLE \(method.rawValue) (\(percent == 0.5 ? "0.5" : "\(Int(percent))")) REPEATABLE (\(seed))", reserving: ["FROM access_log TABLESAMPLE BERNOULLI (0.5) REPEATABLE (99)"])
            grid(sample)
            FlowLayout(spacing: 14) {
                key(AccessInk.table.opacity(0.3), lang.t("a page of the table", "uma página da tabela"))
                key(AccessInk.kept, lang.t("rows drawn", "linhas sorteadas"))
                key(AccessInk.wasted, lang.t("a burst of errors", "uma rajada de erros"))
            }
            ValueSlider(label: lang.t("seed", "semente"), value: Binding { Double(seed) } set: { chosenSeed = $0 }, range: 1...99, text: "\(seed)")
            ScoreRow {
                ScoreTile(lang.number(read), lang.t("pages read", "páginas lidas"), tint: method == .system ? AccessInk.kept : AccessInk.wasted, minimum: 79)
                ScoreTile(lang.number(sample.rows), lang.t("rows", "linhas"), tint: AccessInk.table, minimum: 79)
                ScoreTile(sample.estimate.map { lang.percent($0, digits: 1) } ?? "?", lang.t("errors, from the sample", "erros, pela amostra"), tint: AccessInk.now, minimum: 79)
                ScoreTile(lang.percent(TableSample.truth, digits: 1), lang.t("errors, in the table", "erros, na tabela"), tint: AccessInk.now, lit: false, minimum: 79)
            }
            FigureNote(note(method), reserving: TableSample.Method.allCases.map(note), lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
    }

    private func grid(_ sample: TableSample) -> some View {
        let columns = max(Int(width / (10.5 * scale.figureScale)), 24), lines = (TableSample.pages + columns - 1) / columns, side = width / CGFloat(columns)
        return Canvas { context, _ in
            for (page, taken) in sample.taken.enumerated() {
                let box = CGRect(x: CGFloat(page % columns) * side, y: CGFloat(page / columns) * side, width: side - 1.5, height: side - 1.5)
                context.fill(Path(roundedRect: box, cornerRadius: 1.5), with: .color(AccessInk.table.opacity(0.2)))
                // The height of the green is how much of the page was taken; a single row still shows.
                if taken > 0 {
                    let height = max(box.height * min(Double(taken) / 104, 1), 2)
                    context.fill(Path(CGRect(x: box.minX, y: box.maxY - height, width: box.width, height: height)), with: .color(AccessInk.kept))
                }
                if TableSample.burst.contains(page) { context.stroke(Path(roundedRect: box.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 1.5), with: .color(AccessInk.wasted), lineWidth: 1.5) }
            }
        }
        .frame(height: CGFloat(lines) * side)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityLabel(lang.t("\(sample.pagesWithRows) of the \(lang.number(TableSample.pages)) pages have rows in the sample", "\(sample.pagesWithRows) das \(lang.number(TableSample.pages)) páginas têm linhas na amostra"))
    }

    private func key(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 10, height: 10)
            Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
    }

    private func note(_ method: TableSample.Method) -> String {
        method == .system
            ? lang.t("Whole pages are drawn. It reads almost nothing, but neighboring rows come together: the burst enters in full pages or not at all, and **the estimate jumps from one seed to another**.",
                     "O sorteio é de páginas inteiras. Lê quase nada, mas linhas vizinhas vêm juntas: a rajada entra em páginas cheias ou não entra, e **a estimativa pula de uma semente para outra**.")
            : lang.t("Each row is drawn on its own. The sample passes through the burst in the right proportion, and **the price is reading every page**.",
                     "Cada linha é sorteada sozinha. A amostra passa pela rajada na proporção certa, e **o preço é ler todas as páginas**.")
    }
}

// MARK: The injection

private struct InjectionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var typed = terms[1]

    private static let terms = ["Ana Souza", "x' OR '1'='1", "Joana D'Arc", "x'; DROP TABLE customers; --", "x' UNION SELECT * FROM customers --"]

    private var term: String { photographed.map { Self.terms[($0 + 1) % Self.terms.count] } ?? typed }

    var body: some View {
        let query = InjectedQuery(term), font = Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text(lang.t("name searched for", "nome buscado")).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
                    LimitedField(Binding { term } set: { typed = $0 }, upTo: .characters(48)) {
                        TextField(lang.t("name", "nome"), text: $0)
                            .accessibilityLabel(lang.t("name searched for", "nome buscado"))
                            .textFieldStyle(.roundedBorder).font(font).autocorrectionDisabled()
                    }
                }
                .frame(maxWidth: 420 * scale.figureScale)
                FlowLayout(spacing: 6) {
                    ForEach(Self.terms, id: \.self) { example in
                        Button { typed = example } label: { Text(example).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, design: .monospaced)) }
                            .buttonStyle(.bordered).figureControls()
                    }
                }
            }
            SideBySide(minimum: 620, spacing: 14) {
                panel(lang.t("glued into the text", "colado no texto")) {
                    text([(InjectedQuery.before, false), (term, true), (InjectedQuery.after, false)])
                    tree(query)
                }
                panel(lang.t("sent as a parameter", "mandado como parâmetro")) {
                    text([("SELECT * FROM customers WHERE name = $1", false)])
                    NodeTree(node: .operation("=", [.leaf("name", added: false), .leaf("$1", added: false)], added: false))
                    HStack(spacing: 6) {
                        KeyChip("$1", tint: AccessInk.index)
                        Image(systemName: "arrow.left").foregroundStyle(Theme.secondary).accessibilityHidden(true)
                        KeyChip(term.isEmpty ? " " : NodeTree.shortened(term), tint: AccessInk.now, look: .lit, size: 11)
                    }
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                }
            }
            FigureNote(note(query), reserving: Self.terms.map { note(InjectedQuery($0)) }, lines: .center)
                .frame(maxWidth: 600 * scale.figureScale)
        }
        .frame(maxWidth: 720 * scale.figureScale)
    }

    private func panel<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 12) {
            Text(title).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.secondary)
            content()
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 206 * scale.figureScale, alignment: .top)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    /// The command, with what came from the user in another color.
    private func text(_ pieces: [(String, Bool)]) -> some View {
        var whole = AttributedString()
        for (piece, user) in pieces {
            var part = AttributedString(piece)
            part.foregroundColor = user ? AccessInk.now : Theme.text
            if user { part.backgroundColor = AccessInk.now.opacity(0.16) }
            whole += part
        }
        return Text(whole).font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced)).lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func tree(_ query: InjectedQuery) -> some View {
        switch query.reading {
        case .parsed(let node, let extra):
            NodeTree(node: node)
            others(extra)
        case .combined(let node, let operation, let other, let extra):
            NodeTree(node: node)
            brought(operation, other)
            others(extra)
        case .unread(let from):
            Label(lang.t("not read by this figure, from \(from) on", "a figura não lê, a partir de \(from)"), systemImage: "questionmark.circle.fill")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35, weight: .semibold)).foregroundStyle(AccessInk.now)
                .padding(.top, 14)
        case .syntaxError(let near):
            Label(near.isEmpty ? lang.t("syntax error at end of input", "erro de sintaxe no fim do texto") : lang.t("syntax error near \(near)", "erro de sintaxe perto de \(near)"), systemImage: "xmark.octagon.fill")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35, weight: .semibold)).foregroundStyle(AccessInk.wasted)
                .padding(.top, 14)
        }
    }

    private func others(_ extra: [String]) -> some View {
        ForEach(extra.indices, id: \.self) { brought(lang.t("another statement", "outro comando"), extra[$0]) }
    }

    /// A whole command that came in the term.
    private func brought(_ title: String, _ sql: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(Theme.scaled(11, scale: scale, maxFactor: 1.35)).foregroundStyle(AccessInk.wasted)
            KeyChip(sql, tint: AccessInk.wasted, look: .lit, size: 11)
        }
    }

    private func note(_ query: InjectedQuery) -> String {
        let parameter = lang.t("As a parameter, the whole text is a name nobody has.", "Como parâmetro, o texto inteiro é um nome que ninguém tem.")
        return switch query.reading {
        case .syntaxError:
            lang.t("It does not even take an attack: a quote in the wrong place is enough to break the statement. **The value is being read as SQL**; as a parameter, it's just a name.",
                   "Nem precisa ser um ataque: uma aspa no lugar errado basta para quebrar o comando. **O valor está sendo lido como SQL**; como parâmetro, ele é só um nome.")
        case .unread:
            lang.t("This figure only reads comparisons, `UNION` and `;`, and cannot tell what this text does. PostgreSQL would read it all: **what was typed went in as SQL**. \(parameter)",
                   "Esta figura só lê comparações, `UNION` e `;`, e não sabe dizer o que este texto faz. O PostgreSQL leria tudo: **o que foi digitado entrou como SQL**. \(parameter)")
        case .combined(_, let operation, _, _):
            lang.t("The quote closes the string, and `\(operation)` glues on **a query the program never wrote**: its rows come back as if they were customers. If the number or the types of the columns don't match, the server refuses it, and the attacker tries again. \(parameter)",
                   "A aspa fecha a string, e o `\(operation)` cola **uma consulta que o programa nunca escreveu**: as linhas dela voltam como se fossem clientes. Se o número ou os tipos das colunas não batem, o servidor recusa, e o atacante tenta de novo. \(parameter)")
        case .parsed(_, let extra) where !extra.isEmpty:
            lang.t("The quote closes the string, the `;` closes the statement, and **what comes next is another one**. The `--` hides the quote left over. \(parameter)",
                   "A aspa fecha a string, o `;` fecha o comando, e **o que vem depois é outro**. O `--` esconde a aspa que sobrou. \(parameter)")
        case .parsed where query.searchedInstead != nil:
            lang.t("The tree has the same shape, but **the two sides look for different names**: concatenated, the quote was read as SQL, and the search is for `\(query.searchedInstead!)`; as a parameter, it is for the text exactly as it was typed.",
                   "A árvore tem a mesma forma, mas **os dois lados procuram nomes diferentes**: concatenada, a aspa foi lida como SQL, e a busca é por `\(query.searchedInstead!)`; como parâmetro, pelo texto exatamente como foi digitado.")
        case .parsed where query.isComparison:
            lang.t("With an ordinary name, both sides do the same thing, and the defect goes unnoticed. Put a quote in the text.",
                   "Com um nome comum, os dois lados fazem a mesma coisa, e o defeito passa despercebido. Ponha uma aspa no texto.")
        case .parsed:
            lang.t("**The tree changed shape**: the term brought operators with it. With the parameter, the tree was ready before the value arrived, and the value can only be a leaf.",
                   "**A árvore mudou de forma**: o termo trouxe operadores com ele. Com o parâmetro, a árvore estava pronta antes de o valor chegar, e o valor só pode ser uma folha.")
        }
    }
}

/// A condition's tree, with what came from the user in another color.
private struct NodeTree: View {
    let node: InjectedQuery.Node

    /// A long name widened the figure past the card. In full, it's in the command just above.
    static func shortened(_ text: String) -> String { text.count > 24 ? "\(text.prefix(13))…\(text.suffix(9))" : text }

    var body: some View {
        branch(node, "n").wires(wires(node, "n"))
    }

    private func branch(_ node: InjectedQuery.Node, _ id: String) -> AnyView {
        switch node {
        case .leaf(let text, let added):
            AnyView(KeyChip(Self.shortened(text), tint: added ? AccessInk.now : AccessInk.index, look: added ? .lit : .plain, size: 11).wireEnd(id))
        case .operation(let name, let operands, let added):
            AnyView(VStack(spacing: 18) {
                KeyChip(name, tint: added ? AccessInk.now : AccessInk.table, look: added ? .lit : .plain, size: 12).wireEnd(id)
                HStack(alignment: .top, spacing: 10) { ForEach(operands.indices, id: \.self) { branch(operands[$0], "\(id).\($0)") } }
            })
        }
    }

    private func wires(_ node: InjectedQuery.Node, _ id: String) -> [Wire] {
        guard case .operation(_, let operands, let added) = node else { return [] }
        return operands.indices.flatMap { [Wire(from: id, to: "\(id).\($0)", tint: added ? AccessInk.now : Theme.secondary, lit: added)] + wires(operands[$0], "\(id).\($0)") }
    }
}
