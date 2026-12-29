import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Uma célula por trecho": a tabela do CYK em triângulo. O passo preenche uma célula, e a lista ao
/// lado mostra os cortes que ela tentou; escolher um corte acende as duas células de onde ele vem.
struct CYKDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var source = "n + n + n"
    @State private var step = 0
    @State private var picked: Int?
    @State private var tables = BoundedCache<String, CYKTable>(capacity: 8)

    var body: some View {
        let words = EarleyTrace.words(in: EarleyTrace.limited(source))
        let table = tables.value(for: words.joined(separator: " ")) { CYKTable(words: words) }
        let order = table.order
        VStack(alignment: .leading, spacing: 14) {
            rules
            DemoInput(text: $source, presets: ["n + n + n", "n + n + n + n", "n + n", "n + + n"], keep: EarleyTrace.limited)
            if order.isEmpty {
                DemoFailure(message: app.t("Type at least one token.", "Digite pelo menos um token."))
            } else {
                TraceSteps(step: $step, messages: order.map { message(table, $0) }, kind: { $0 == order.count - 1 ? (table.accepted ? .accept : .error) : .other }) { step in
                    Columns(split: .fraction(0.58), spacing: 16, stacked: room < 600) {
                        triangle(table, order, step)
                        cuts(table, order[step])
                    }
                }
            }
        }
        .onChange(of: source) { step = 0; picked = nil }
        .onChange(of: step) { picked = nil }
    }

    private var rules: some View {
        FlowLayout(spacing: 14, centered: true) {
            LabelText(app.t("grammar", "gramática"), tracking: 1)
            ForEach(["S → S P", "S → n", "P → O S", "O → \"+\""], id: \.self) { rule in
                Text(rule).font(.system(size: 12.5 * scale, weight: .medium, design: .monospaced)).foregroundStyle(Theme.text)
            }
        }
    }

    // MARK: - O triângulo

    private func triangle(_ table: CYKTable, _ order: [CYKTable.Cell], _ step: Int) -> some View {
        let count = table.words.count
        let cut = picked.map { table.cuts(of: order[step])[$0] }
        return FillWidth(limit: CGFloat(count) * 74 * scale) { width in
            let side = width / CGFloat(count)
            let height = 40 * scale
            ZStack(alignment: .topLeading) {
                ForEach(Array(order.enumerated()), id: \.element) { i, cell in
                    self.cell(table, cell, isFilled: i <= step, isCurrent: i == step, role: cut?.left == cell ? .left : cut?.right == cell ? .right : nil) { self.step = i }
                        .frame(width: side - 5, height: height - 5)
                        .position(
                            x: (CGFloat(cell.start) + CGFloat(cell.length) / 2) * side,
                            y: (CGFloat(count - cell.length) + 0.5) * height
                        )
                }
                ForEach(table.words.indices, id: \.self) { i in
                    let isInside = i >= order[step].start && i < order[step].start + order[step].length
                    VStack(spacing: 0) {
                        Capsule().fill(isInside ? Theme.link : .clear).frame(width: side, height: 3 * scale)
                        Text(table.words[i])
                            .font(.system(size: 15 * scale, weight: .bold, design: .monospaced))
                            .foregroundStyle(table.words[i] == "+" ? TokenPalette.op : TokenPalette.number)
                        Text("\(i)").font(.system(size: 10 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                    }
                    .position(x: (CGFloat(i) + 0.5) * side, y: CGFloat(count) * height + 20 * scale)
                }
            }
            .frame(width: width, height: CGFloat(count) * height + 40 * scale)
        }
    }

    private enum Role { case left, right }

    private func color(_ role: Role) -> Color { role == .left ? TokenPalette.number : TokenPalette.nonterminal }

    private func cell(
        _ table: CYKTable, _ cell: CYKTable.Cell, isFilled: Bool, isCurrent: Bool, role: Role?, go: @escaping () -> Void
    ) -> some View {
        let symbols = table.symbols(in: cell)
        let shape = RoundedRectangle(cornerRadius: 6 * scale, style: .continuous)
        let border = role.map(color) ?? (isCurrent ? Theme.link : Theme.edge)
        return Button(action: go) {
            Group {
                if !isFilled {
                    Color.clear
                } else if symbols.isEmpty {
                    Text(app.t("none", "nada")).font(.system(size: 10.5 * scale)).foregroundStyle(Theme.secondary)
                } else {
                    HStack(spacing: 4) {
                        ForEach(symbols, id: \.self) { symbol in
                            let ways = table.derivations(of: symbol, in: cell)
                            Text(ways > 1 ? "\(symbol) ×\(ways)" : symbol)
                                .font(.system(size: 14 * scale, weight: .bold, design: .monospaced))
                                .foregroundStyle(ways > 1 ? TokenPalette.op : Theme.text)
                        }
                    }
                }
            }
            .lineLimit(1)
            .fixedSize(horizontal: isFilled, vertical: false)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background((role.map(color) ?? Theme.link).opacity(role != nil ? 0.3 : isCurrent ? 0.26 : isFilled && !symbols.isEmpty ? 0.1 : 0), in: shape)
            .background(Theme.node, in: shape)
            .overlay(shape.strokeBorder(border, style: StrokeStyle(lineWidth: isCurrent || role != nil ? 2.2 : 1, dash: isFilled ? [] : [3, 3])))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(cell.length == 1
            ? "Token \(cell.start)"
            : app.t("Tokens \(cell.start) to \(cell.start + cell.length - 1)", "Tokens \(cell.start) a \(cell.start + cell.length - 1)"))
        .accessibilityValue(!isFilled ? app.t("not filled yet", "ainda vazia") : symbols.isEmpty ? app.t("no symbol", "nenhum símbolo") : symbols.joined(separator: ", "))
    }

    // MARK: - Os cortes

    private func cuts(_ table: CYKTable, _ cell: CYKTable.Cell) -> some View {
        let cuts = table.cuts(of: cell)
        return DemoPanel {
            PanelLabel(app.t("cuts tried", "cortes tentados"), note: cuts.isEmpty ? nil : "\(cuts.count)")
            if cuts.isEmpty {
                Text(app.t("One token can't be cut: the cell comes straight from a rule with a terminal.", "Um token não se corta: a célula vem direto de uma regra com terminal."))
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(cuts.enumerated()), id: \.offset) { i, cut in row(table, cut, isPicked: picked == i) { picked = picked == i ? nil : i } }
        }
        // A célula do topo tem um corte por token menos um: o painel já nasce com a altura dela.
        .frame(minHeight: (50 + CGFloat(table.words.count - 1) * 30) * scale, alignment: .top)
    }

    private func row(_ table: CYKTable, _ cut: CYKTable.Cut, isPicked: Bool, pick: @escaping () -> Void) -> some View {
        let show = { (cell: CYKTable.Cell) in
            let symbols = table.symbols(in: cell)
            return symbols.isEmpty ? app.t("none", "nada") : symbols.joined(separator: " ")
        }
        let shape = RoundedRectangle(cornerRadius: 5 * scale)
        return Button(action: pick) {
            HStack(spacing: 6) {
                Text("\(cut.left.length)+\(cut.right.length)").foregroundStyle(Theme.secondary)
                Text(show(cut.left)).foregroundStyle(color(.left)).frame(minWidth: 26 * scale)
                Text(show(cut.right)).foregroundStyle(color(.right)).frame(minWidth: 26 * scale)
                Spacer(minLength: 4)
                Text(cut.rules.first.map { "\($0.lhs) → \($0.rhs.joined(separator: " "))" } ?? app.t("no rule", "sem regra"))
                    .fontWeight(cut.rules.isEmpty ? .regular : .bold)
                    .foregroundStyle(cut.rules.isEmpty ? Theme.secondary : Theme.pass)
            }
            .font(.system(size: 12 * scale, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isPicked ? Theme.link.opacity(0.22) : Theme.fillHover, in: shape)
            .overlay(shape.strokeBorder(cut.rules.isEmpty ? .clear : Theme.pass.opacity(0.7)))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func message(_ table: CYKTable, _ cell: CYKTable.Cell) -> String {
        let end = cell.start + cell.length
        let symbols = table.symbols(in: cell)
        let found = symbols.map { "<code>\($0)</code>" }.joined(separator: ", ")
        if cell.length == 1 {
            let word = TraceText.code(table.words[cell.start])
            return symbols.isEmpty
                ? app.t("No rule produces \(word).", "Nenhuma regra produz \(word).")
                : app.t("Token \(cell.start) is \(word): \(found) produces it.", "O token \(cell.start) é \(word): \(found) o produz.")
        }
        let tried = cell.length - 1
        let cuts = app.t(tried == 1 ? "one cut" : "\(tried) cuts", tried == 1 ? "um corte" : "\(tried) cortes")
        let ways = symbols.first.map { table.derivations(of: $0, in: cell) } ?? 0
        if symbols.isEmpty { return app.t("Tokens \(cell.start) to \(end - 1): \(cuts), and no rule fits.", "Tokens \(cell.start) a \(end - 1): \(cuts), e nenhuma regra serve.") }
        return app.t("Tokens \(cell.start) to \(end - 1): \(cuts). \(found) fits", "Tokens \(cell.start) a \(end - 1): \(cuts). \(found) serve")
            + (ways > 1 ? app.t(", in \(ways) ways.", ", de \(ways) formas.") : ".")
    }
}
