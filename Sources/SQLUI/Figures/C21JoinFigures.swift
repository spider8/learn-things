import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Three tables, level by level: the best path of each one, of each pair and of the whole set.
struct JoinOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent

    /// The level in view at each step; on the last, the chosen path stays highlighted.
    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2600)) { step in
            VStack(spacing: 0) {
                level(1, lang.t("one table", "uma tabela"), shown: true) {
                    box("order_items", JoinSearch.items, lit: step == 0 || step == 3)
                    box("orders", JoinSearch.orders, lit: step == 0 || step == 3)
                    box("customers", JoinSearch.customers, detail: "state = 'AM'", lit: step == 0 || step == 3)
                }
                wires([(1, 2), (2, 2), (0, 0), (1, 0)], chosen: step == 3 ? [(1, 2), (2, 2)] : [], shown: step >= 1)
                level(2, lang.t("two tables", "duas tabelas"), shown: step >= 1) {
                    box("order_items\norders", JoinSearch.itemsOrders, lit: step == 1, faded: step == 3)
                    box("order_items\ncustomers", nil, lit: false)
                    box("orders\ncustomers", JoinSearch.ordersCustomers, lit: step == 1 || step == 3)
                }
                wires([(0, 0.25), (2, 1.75)], chosen: step == 3 ? [(2, 1.75)] : [], shown: step >= 2)
                level(3, lang.t("all three", "as três"), shown: step >= 2) {
                    offer("+ customers", JoinSearch.fromItemsOrders, lit: step == 2, lost: step == 3)
                    offer("+ order_items", JoinSearch.fromOrdersCustomers, lit: step >= 2)
                }
            }
            .frame(maxWidth: 520 * scale.figureScale)
        }
    }

    private func level(_ number: Int, _ title: String, shown: Bool, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("Level \(number): \(title)", "Nível \(number): \(title)"), color: Theme.secondary)
            HStack(alignment: .top, spacing: 8) { content() }
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(shown ? 1 : 0)
        .accessibilityHidden(!shown)
    }

    private func box(_ name: String, _ path: JoinSearch.Path?, detail: String? = nil, lit: Bool, faded: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(name)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.2, weight: .semibold, design: .monospaced))
                .foregroundStyle(path == nil || faded ? Theme.secondary : Theme.text)
                .strikethrough(path == nil)
                .multilineTextAlignment(.center)
                .fixedSize()
            if let path {
                cost(path, lost: false)
            } else {
                FigureNote(lang.t("no condition links the two", "nenhuma condição liga as duas"), lines: .center)
            }
            if let detail { FigureNote("`\(detail)`") }
        }
        .modifier(PathBox(lit: lit, faded: path == nil || faded))
        .accessibilityElement(children: .combine)
    }

    private func offer(_ name: String, _ path: JoinSearch.Path, lit: Bool, lost: Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(name)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .semibold, design: .monospaced))
                .foregroundStyle(lost ? Theme.secondary : Theme.text)
                .fixedSize()
            cost(path, lost: lost)
        }
        .modifier(PathBox(lit: lit, faded: lost))
        .accessibilityElement(children: .combine)
    }

    private func cost(_ path: JoinSearch.Path, lost: Bool) -> some View {
        VStack(spacing: 1) {
            Text(lang.t(path.cost, path.cost.replacing(".", with: ",")))
                .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(lost ? Theme.secondary : Theme.text)
                .strikethrough(lost)
            FigureNote(lang.many(path.rows, "row", "rows", "linha", "linhas"))
        }
    }

    /// The lines between two levels, from column to column (0 to 2).
    private func wires(_ links: [(from: Double, to: Double)], chosen: [(Double, Double)], shown: Bool) -> some View {
        Canvas { context, size in
            let column = size.width / 3
            for link in links {
                let kept = chosen.contains { $0.0 == link.from && $0.1 == link.to }
                var line = Path()
                line.move(to: CGPoint(x: column * (link.from + 0.5), y: 2))
                line.addLine(to: CGPoint(x: column * (link.to + 0.5), y: size.height - 2))
                context.stroke(line, with: .color(kept ? accent : Theme.tertiary.opacity(chosen.isEmpty ? 0.8 : 0.35)), lineWidth: kept ? 2.5 : 1.5)
            }
        }
        .frame(height: 24 * scale.figureScale)
        .opacity(shown ? 1 : 0)
        .accessibilityHidden(true)
    }

    private var notes: [String] { [
        lang.t("The cheapest way to read each table on its own. `customers` already comes with its filter, down to one row.",
               "O jeito mais barato de ler cada tabela sozinha. `customers` já vem com o filtro dela, reduzida a uma linha."),
        lang.t("Now the pairs with a condition between them. For each one the planner tries nested loop, hash and merge, and keeps only the best.",
               "Agora os pares com uma condição entre si. Em cada um o planner experimenta nested loop, hash e merge, e guarda só o melhor."),
        lang.t("The three together come from a pair plus the table that is missing. The cost of the pair is already in the total.",
               "As três juntas saem de um par e da tabela que falta. O custo do par já está no total."),
        lang.t("The path that starts with the one customer from AM wins. With `join_collapse_limit = 1`, the written order would force the other one: twice the cost.",
               "Ganha o caminho que começa pelo único cliente do AM. Com `join_collapse_limit = 1`, a ordem escrita obrigaria o outro: o dobro do custo."),
    ] }
}

private struct PathBox: ViewModifier {
    @Environment(\.figureAccent) private var accent
    let lit: Bool, faded: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        content
            .padding(.horizontal, 6)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(accent.opacity(lit ? 0.14 : 0), in: shape)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(lit ? accent : Theme.hairline, style: StrokeStyle(lineWidth: lit ? 1.5 : 1, dash: faded ? [4, 3] : [])))
    }
}

/// The size of the search: the join graph, each level's sets, the pairs and the measured time.
struct JoinSizeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var tables = 6
    @State private var shape = JoinSearch.Shape.complete

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                FigurePicker(label: lang.t("Shape of the graph", "Forma do grafo"), selection: $shape, options: [
                    (.complete, lang.t("all linked to all", "todas com todas")), (.chain, lang.t("in a chain", "em corrente")),
                ])
                HStack(spacing: 10) {
                    Slider(value: Binding { Double(tables) } set: { tables = Int($0.rounded()) }, in: 2...10, step: 1) { Text(lang.t("Tables", "Tabelas")) }
                        .labelsHidden()
                        .frame(maxWidth: 220)
                    FigureTitle(lang.t("\(tables) tables", "\(tables) tabelas")).fixedSize()
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) { graph; levels.frame(width: 280 * scale.figureScale) }
                VStack(spacing: 14) { graph; levels.frame(maxWidth: 320) }
            }
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("sets", "conjuntos"), value: lang.number(sets.reduce(0, +)))
                ValueChip(name: lang.t("pairs tried", "pares experimentados"), value: lang.number(JoinSearch.pairs(tables, shape)), tint: TokenPalette.number)
                ValueChip(name: lang.t("planning", "planejar"), value: time, tint: TokenPalette.op)
            }
            .contentTransition(.numericText())
            FigureNote(note, reserving: [complete, chain], lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: tables)
        .animation(still ? nil : .smooth(duration: 0.35), value: shape)
    }

    private var sets: [Int] { (1...tables).map { JoinSearch.sets(tables, size: $0, shape) } }

    private var time: String {
        JoinSearch.measured(tables, shape).formatted(.number.precision(.fractionLength(tables > 8 && shape == .complete ? 1 : 2)).locale(lang.locale)) + " ms"
    }

    private var graph: some View {
        let side = 132 * scale.figureScale, dot = 22 * scale.figureScale
        let radius = (side - dot) / 2, links = pairs
        func center(_ i: Int) -> CGPoint {
            let angle = 2 * Double.pi * Double(i) / Double(tables) - .pi / 2
            return CGPoint(x: side / 2 + radius * cos(angle), y: side / 2 + radius * sin(angle))
        }
        return ZStack {
            Canvas { context, _ in
                for (a, b) in links {
                    var line = Path()
                    line.move(to: center(a))
                    line.addLine(to: center(b))
                    context.stroke(line, with: .color(Theme.secondary.opacity(shape == .complete ? 0.5 : 0.9)), lineWidth: shape == .complete ? 1 : 2)
                }
            }
            ForEach(0..<tables, id: \.self) { i in
                Text("\(i + 1)")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.text)
                    .frame(width: dot, height: dot)
                    .background(TokenPalette.identifier.opacity(0.35), in: .circle)
                    .background(Theme.panel, in: .circle)
                    .overlay(Circle().strokeBorder(TokenPalette.identifier))
                    .position(center(i))
            }
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Graph of the joins: \(tables) tables, \(lang.many(links.count, "link", "links", "ligação", "ligações"))", "Grafo dos joins: \(tables) tabelas, \(lang.many(links.count, "link", "links", "ligação", "ligações"))"))
    }

    private var pairs: [(Int, Int)] {
        (0..<tables).flatMap { a in (a + 1..<max(tables, a + 1)).map { (a, $0) } }.filter { shape == .complete || $0.1 == $0.0 + 1 }
    }

    /// One bar per level, on the scale of the largest of them with ten tables.
    private var levels: some View {
        let tall = 92 * scale.figureScale, most = 252.0
        return VStack(spacing: 5) {
            FigureTitle(lang.t("Sets kept at each level", "Conjuntos guardados em cada nível"), color: Theme.secondary)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(1...10, id: \.self) { size in
                    let count = size <= tables ? sets[size - 1] : 0
                    VStack(spacing: 2) {
                        Text(count > 0 ? "\(count)" : " ")
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.2).monospacedDigit())
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                        RoundedRectangle(cornerRadius: 2).fill(TokenPalette.identifier.opacity(0.7))
                            .frame(height: count > 0 ? max(tall * Double(count) / most, 2) : 0)
                        Text("\(size)")
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.2, weight: .medium).monospacedDigit())
                            .foregroundStyle(size <= tables ? Theme.text : Theme.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: tall + 34 * scale.figureScale, alignment: .bottom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Sets kept at each level", "Conjuntos guardados em cada nível"))
        .accessibilityValue(sets.map(String.init).joined(separator: ", "))
    }

    private var note: String { shape == .complete ? complete : chain }

    private var complete: String {
        lang.t("With every table linked to every other, any set is worth considering. One more table roughly triples the pairs, and the time follows them: about a millionth of a second each.",
               "Com todas ligadas a todas, qualquer conjunto vale a pena. Uma tabela a mais quase triplica os pares, e o tempo os acompanha: perto de um milionésimo de segundo cada.")
    }

    private var chain: String {
        lang.t("In a chain, only sets of neighbors have a condition between them. Ten tables here cost almost the same as five all linked to each other.",
               "Em corrente, só conjuntos de vizinhas têm condição entre si. Dez tabelas aqui custam quase o mesmo que cinco ligadas todas entre si.")
    }
}
