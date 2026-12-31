import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Precedence lab": change each operator's level and associativity and watch the tree rearrange
/// itself without changing the parser.
struct PrattLab: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var showTrace = false

    // Each input and table pair stays in the engine's cache; opening the trace only redraws.
    var body: some View {
        @Bindable var app = app
        let source = app.prattExpression
        let outcome = InputLimit.prattLab.run(source, language: app.language) { app.engine.pratt($0, operators: app.prattOperators) }
        let run = try? outcome.get()
        let tokens = run?.tokens ?? []
        VStack(alignment: .leading, spacing: 14) {
            Columns(split: .leading(330 * scale), stacked: room < 640) {
                DemoPanel {
                    HStack {
                        PanelLabel(app.t("Operator table", "Tabela de operadores"))
                        Spacer()
                        Button(app.t("Reset defaults", "Restaurar padrão")) { app.prattOperators = .standard }
                            .controlSize(.demo(scale))
                            .disabled(app.prattOperators == .standard)
                    }
                    OperatorTableEditor(table: $app.prattOperators)
                }

                DemoPanel {
                    PanelLabel(app.t("Expression", "Expressão"))
                    DemoInput(text: $app.prattExpression, label: app.t("Expression", "Expressão"))
                    PanelLabel(app.t("Binding powers around each operator", "Forças em volta de cada operador"))
                    TokenStrip(tokens: tokens.filter { $0.type != .eof }) { i, token in
                        caption(i, token, tokens: tokens)
                    }
                    PanelLabel(app.t("Resulting grouping", "Agrupamento resultante"))
                    if let run, let paren = run.parenthesized {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(paren)
                                .fixedSize(horizontal: false, vertical: true)
                                .font(.system(size: 15 * scale, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.text)
                            if let result = run.value.map({ "= \($0)" }) ?? run.valueNote {
                                Text(result)
                                    .font(.system(size: 12 * scale, design: .monospaced))
                                    .foregroundStyle(Theme.secondary)
                            }
                        }
                        .textSelection(.enabled)
                    } else {
                        Text(run == nil
                            ? app.t("no grouping: the input is too long", "sem agrupamento: a entrada é longa demais")
                            : app.t("no grouping: the input has a syntax error", "sem agrupamento: a entrada tem erro de sintaxe"))
                            .font(.system(size: 12 * scale))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }

            switch outcome {
            case .success(let run):
                if let tree = run.tree {
                    TreeView(roots: [tree])
                } else if let error = run.error {
                    SyntaxFailure(source: source, error: error)
                }
            case .failure(let error):
                DemoFailure(message: error.message)
            }

            DisclosureGroup(isExpanded: $showTrace) {
                if let run { PrattCallTree(run: run) }
            } label: {
                Text(app.t("Show parseExpr() call trace", "Ver o rastro das chamadas de parseExpr()"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if reduceMotion { showTrace.toggle() } else { withAnimation { showTrace.toggle() } }
                    }
                    .accessibilityAddTraits(.isButton)
            }
            .font(.system(size: 12 * scale))
            .foregroundStyle(Theme.secondary)
        }
    }

    private func caption(_ i: Int, _ token: GuideToken, tokens: [GuideToken]) -> String? {
        guard token.type == .op else { return nil }
        let prev = i > 0 ? tokens[i - 1] : nil
        let prefix = token.text == "-" && (prev == nil || prev!.type == .op || prev!.type == .lparen)
        if prefix { return app.t("prefix · \(OperatorTable.prefixPower)", "prefixo · \(OperatorTable.prefixPower)") }
        guard let bp = app.prattOperators.bindingPower(token.text) else { return nil }
        return "\(bp.left) · \(bp.right)"
    }
}

/// The trace as a tree: each parseExpr call with what it read, and the calls it made.
private struct PrattCallTree: View {
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let run: PrattRun

    var body: some View {
        let lines = run.log.map(PrattCallLine.init)
        let nodes = lines.enumerated().map { index, line in
            OutlineNode(index, depth: run.log[index].depth, line.title, note: line.note, tint: line.tint)
        }
        // Nested parentheses go past the card's width: then the tree scrolls sideways.
        let indent = CGFloat(run.log.map(\.depth).max() ?? 0) * 24 * scale.figureScale
        let tree = OutlineTree(nodes, selected: Set(lines.indices.filter { !lines[$0].isPeek }))
        VStack(spacing: 8) {
            if indent + 150 * scale > room * scale - 20 {
                ScrollView(.horizontal) { tree.frame(width: indent + 300 * scale, alignment: .leading) }
                    .horizontalScrollCue()
            } else {
                tree
            }
            if let error = run.error {
                Label(RichText.plain(error.message), systemImage: "xmark.octagon.fill")
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(Theme.fail)
            }
        }
        .textSelection(.enabled)
        .padding(10)
        .frame(maxWidth: .infinity)
        .inset()
    }
}

/// A line of the engine's trace, with the token (or the call) separated from what happened to it.
struct PrattCallLine: Equatable {
    var title: String
    var note: String?
    var tint: Color = Theme.tertiary
    /// The operator was only peeked at, and is left for the caller.
    var isPeek = false

    init(_ line: PrattRun.LogLine) {
        let text = line.text
        if let match = text.wholeMatch(of: /(nud: operan[a-z]+) (.+)/) {
            title = String(match.2)
            note = String(match.1)
            tint = Double(title) == nil ? TokenPalette.identifier : TokenPalette.number
        } else if let match = text.wholeMatch(of: /nud (?:of|de) (prefix )?"(.)"( prefixo)?: (.+)/) {
            title = String(match.2)
            note = (match.1.map { $0 + "nud" } ?? "nud") + (match.3 ?? "") + ": " + match.4
            tint = title == "(" ? TokenPalette.punctuation : TokenPalette.op
        } else if let match = text.wholeMatch(of: /(?:sees|vê) "(.)" \((.+)\): (.+)/) {
            title = String(match.1)
            note = match.2 + ": " + match.3
            tint = TokenPalette.op
            isPeek = !match.2.contains("≥")
        } else {
            title = text
            if text.hasPrefix("parseExpr(") { tint = TokenPalette.nonterminal }
        }
    }
}

struct OperatorTableEditor: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Binding var table: OperatorTable

    var body: some View {
        let headers = [
            app.t("Op.", "Op."),
            app.t("Level", "Nível"),
            app.t("Associates", "Associa à"),
            app.t("Powers", "Forças"),
        ]
        Grid(alignment: .leading, horizontalSpacing: 12 * scale, verticalSpacing: 8 * scale) {
            GridRow {
                ForEach(Array(headers.enumerated()), id: \.offset) { _, header in
                    LabelText(header, color: Theme.secondary, tracking: Theme.columnTracking)
                }
            }
            ForEach(OperatorTable.operators, id: \.self) { op in
                let entry = table.entries[op]!
                GridRow {
                    Text(op)
                        .font(.system(size: 15 * scale, weight: .bold, design: .monospaced))
                        .foregroundStyle(TokenPalette.op)
                    Stepper(value: level(op), in: 1...5) {
                        Text("\(entry.lvl)").font(.system(size: 13 * scale, design: .monospaced)).frame(width: 14 * scale)
                    }
                    .accessibilityLabel(app.t("Level of \(op)", "Nível de \(op)"))
                    Picker(app.t("Associativity of \(op)", "Associatividade de \(op)"), selection: assoc(op)) {
                        Text(app.t("left", "esq.")).tag("L")
                        Text(app.t("right", "dir.")).tag("R")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .segmentedSize(scale)
                    .frame(width: 92 * scale)
                    let bp = table.bindingPower(op)!
                    Text("\(bp.left) · \(bp.right)")
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .controlSize(.demo(scale))
    }

    private func level(_ op: String) -> Binding<Int> {
        Binding(get: { table.entries[op]!.lvl }, set: { table.entries[op]!.lvl = $0 })
    }

    private func assoc(_ op: String) -> Binding<String> {
        Binding(get: { table.entries[op]!.assoc }, set: { table.entries[op]!.assoc = $0 })
    }
}
