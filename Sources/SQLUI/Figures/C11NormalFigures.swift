import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 11: normalization.
enum C11NormalFigures: String, FigureGroup {
    case closure = "attribute-closure"
    case decomposition = "planilhao-decomposition"
    case spurious = "spurious-join"
    case tradeoff = "bcnf-tradeoff"

    var body: some View {
        switch self {
        case .closure: ClosureFigure()
        case .decomposition: DecompositionFigure()
        case .spurious: SpuriousJoinFigure()
        case .tradeoff: TradeoffFigure()
        }
    }
}

// MARK: The big flat table in four tables

private extension DecompositionSketch.Fact {
    var tint: Color {
        switch self {
        case .customer: RowInk.left
        case .order: RowInk.key
        case .item: RowInk.work
        case .product: RowInk.right
        }
    }
}

/// Five rows split by each column's determinant: identical pieces fall on top of one another.
private struct DecompositionFigure: View {
    typealias Sketch = DecompositionSketch

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mishap = Sketch.Mishap.none

    var body: some View {
        FigureSteps(notes: Sketch.Stage.allCases.map(note), pace: .milliseconds(3000)) { step in
            let sketch = Sketch(Sketch.Stage(rawValue: step)!)
            VStack(spacing: 12) {
                VStack(spacing: 7) {
                    FigurePicker(label: lang.t("Try a write", "Tente uma escrita"), selection: $mishap.animation(.smooth), options: [
                        (.none, lang.t("no write", "sem escrita")), (.rename, lang.t("fix the name", "corrigir o nome")), (.insert, lang.t("new product", "produto novo")), (.delete, lang.t("delete order 37", "apagar o pedido 37")),
                    ])
                    FigureNote(outcome(sketch), color: Theme.text, reserving: Sketch.Mishap.allCases.flatMap { m in Sketch.Stage.allCases.map { outcome(Sketch($0), m) } }, lines: .center)
                        .frame(maxWidth: 560 * scale.figureScale)
                }
                stage(sketch)
            }
        }
    }

    // MARK: The stage

    private static let gap: CGFloat = 12

    private func stage(_ sketch: Sketch) -> some View {
        let s = scale.figureScale, card = 62 * s, pitch = card + 5 * s, head = 44 * s
        return GeometryReader { box in
            let column = (box.size.width - 3 * Self.gap) / 4
            ZStack(alignment: .topLeading) {
                ForEach(sketch.stage.tables, id: \.first!) { table in
                    frame(sketch, table, column: column, head: head, pitch: pitch)
                }
                ForEach(Sketch.Fact.allCases, id: \.self) { fact in
                    let x = CGFloat(fact.rawValue) * (column + Self.gap) + column / 2
                    FigureNote(determinant(fact), color: fact.tint, lines: .center).fixedSize().position(x: x, y: 31 * s)
                    ForEach(Sketch.rows.indices.reversed(), id: \.self) { row in
                        piece(sketch, row, fact, width: column, height: card)
                            .position(x: x, y: head + CGFloat(sketch.slot(row, fact)) * pitch + card / 2)
                    }
                }
                if mishap == .insert, sketch.stage != .joined { newProduct(sketch, column: column, card: card, head: head, pitch: pitch) }
            }
        }
        .frame(height: head + (mishap == .insert ? 6 : 5) * pitch + 4 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.stage.tables.map { "\(name(sketch.stage, $0)): \(lang.many(sketch.count($0), "row", "rows", "linha", "linhas"))" }.joined(separator: ". "))
    }

    private func frame(_ sketch: Sketch, _ table: [Sketch.Fact], column: CGFloat, head: CGFloat, pitch: CGFloat) -> some View {
        let s = scale.figureScale
        let width = CGFloat(table.count) * (column + Self.gap) - Self.gap + 8, height = head + CGFloat(sketch.count(table)) * pitch + 2 * s
        let x = CGFloat(table[0].rawValue) * (column + Self.gap) - 4
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        let joined = sketch.stage == .joined
        return shape.fill(joined ? RowInk.kept.opacity(0.08) : Theme.fill)
            .overlay(shape.strokeBorder(joined ? RowInk.kept.opacity(0.6) : Theme.hairline))
            .overlay(alignment: .top) {
                Text("\(name(sketch.stage, table)) · \(sketch.count(table))")
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .fixedSize()
                    .padding(.top, 6 * s)
            }
            .frame(width: width, height: height)
            .position(x: x + width / 2, y: height / 2)
            .transition(.opacity)
    }

    private func name(_ stage: Sketch.Stage, _ table: [Sketch.Fact]) -> String {
        if stage == .joined { return "join" }
        if table.count == 4 { return "flat_sheet" }
        return table.contains(.item) ? "items" : table.contains(.order) ? "orders" : table.contains(.customer) ? "customers" : "products"
    }

    private func determinant(_ fact: Sketch.Fact) -> String {
        switch fact {
        case .customer: "customer_email"
        case .order: "order_id"
        case .item: lang.t("whole key", "chave inteira")
        case .product: "sku"
        }
    }

    // MARK: A piece of a row

    private func piece(_ sketch: Sketch, _ row: Int, _ fact: Sketch.Fact, width: CGFloat, height: CGFloat) -> some View {
        let r = Sketch.rows[row], effect = sketch.effect(mishap, row: row, fact)
        let alone = sketch.table(of: fact) == [fact]
        let copy = sketch.isCopy(row, fact)
        let tint = switch effect {
        case .none: fact.tint
        case .changed: RowInk.kept
        case .stale, .removed, .lost: RowInk.dropped
        }
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 1) {
            switch fact {
            case .customer:
                if alone { line(r.email, RowInk.left, key: true) }
                line(effect == .changed ? "Henrique A. Alves" : r.name, wraps: true)
                line(r.city, Theme.secondary)
            case .order:
                line(lang.t("order \(r.order)", "pedido \(r.order)"), RowInk.key, key: true)
                line(r.date)
                line(r.email, RowInk.left)
            case .item:
                if alone {
                    line("\(r.order)", RowInk.key, key: true)
                    line(r.sku, RowInk.right, key: true)
                }
                line("\(r.quantity) × \(lang.cents(Double(r.paid)))")
            case .product:
                line(r.sku, RowInk.right, key: true)
                line(r.product, wraps: true)
                line(lang.cents(Double(r.price)), Theme.secondary)
            }
        }
        .strikethrough(effect == .removed || effect == .lost)
        .padding(.horizontal, 6)
        .frame(width: width, height: height, alignment: .leading)
        .background(tint.opacity(effect == .none ? (copy ? 0.05 : 0.14) : 0.26), in: shape)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(effect == .none ? (copy ? 0.45 : 0.5) : 0.95), style: StrokeStyle(lineWidth: effect == .none ? 1 : 1.6, dash: copy && effect == .none || effect == .removed ? [3, 3] : [])))
        .opacity(copy && effect == .none ? 0.62 : 1)
    }

    private func line(_ text: String, _ color: Color = Theme.text, key: Bool = false, wraps: Bool = false) -> some View {
        Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: key ? .bold : .medium))
            .foregroundStyle(color)
            .lineLimit(wraps ? 2 : 1)
            .truncationMode(.tail)
    }

    /// Fone Studio, which hasn't been sold yet: a row in `products`, or an impossible row.
    private func newProduct(_ sketch: Sketch, column: CGFloat, card: CGFloat, head: CGFloat, pitch: CGFloat) -> some View {
        let fits = sketch.acceptsLoneProduct, tint = fits ? RowInk.kept : RowInk.dropped
        let slot = CGFloat(sketch.count(sketch.table(of: .product)))
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return ForEach(Sketch.Fact.allCases.filter { !fits || $0 == .product }, id: \.self) { fact in
            VStack(alignment: .leading, spacing: 1) {
                if fact == .product {
                    line("SKU-099", RowInk.right, key: true)
                    line("Fone Studio")
                    line(lang.cents(129_900), Theme.secondary)
                } else {
                    line(fact == .order ? "order_id" : "", RowInk.key)
                    line("NULL", RowInk.null, key: true)
                }
            }
            .padding(.horizontal, 6)
            .frame(width: column, height: card, alignment: .leading)
            .background(tint.opacity(0.2), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(tint, style: StrokeStyle(lineWidth: 1.6, dash: fits ? [] : [3, 3])))
            .position(x: CGFloat(fact.rawValue) * (column + Self.gap) + column / 2, y: head + slot * pitch + card / 2)
        }
        .transition(.opacity)
    }

    // MARK: As notas

    private func note(_ stage: Sketch.Stage) -> String {
        switch stage {
        case .wide: lang.t("Five rows, four subjects. The dashed pieces are copies of a fact that is already written above.", "Cinco linhas, quatro assuntos. Os pedaços tracejados são cópias de um fato que já está escrito mais acima.")
        case .products: lang.t("**2NF.** What depends only on `sku` moves to a table whose key is `sku`. The pans were there twice; now they are there once.", "**2FN.** O que depende só do `sku` vai para uma tabela com a chave `sku`. O jogo de panelas estava lá duas vezes; agora, uma.")
        case .orders: lang.t("**2NF.** What depends only on `order_id` leaves too. Each order becomes one row, but Henrique is still there twice.", "**2FN.** O que depende só do `order_id` também sai. Cada pedido vira uma linha, mas o Henrique ainda aparece duas vezes.")
        case .customers: lang.t("**3NF.** Name and city depend on the email, which isn't the key of `orders`. They leave with it. Every fact is now written once.", "**3FN.** Nome e cidade dependem do email, que não é a chave de `orders`. Saem junto com ele. Cada fato está escrito uma vez.")
        case .joined: lang.t("The way back: joining the four tables on the keys rebuilds the same five rows.", "O caminho de volta: o join das quatro tabelas pelas chaves refaz as mesmas cinco linhas.")
        }
    }

    private func outcome(_ sketch: Sketch, _ which: Sketch.Mishap? = nil) -> String {
        let alone = sketch.table(of: .customer) == [.customer]
        if sketch.stage == .joined {
            switch which ?? mishap {
            case .none: break
            case .rename: return lang.t("The join is a query, and the write still goes to `customers`: one row changes there, and the join shows the new name in all three.", "O join é uma consulta, e a escrita continua indo para `customers`: lá muda uma linha, e o join mostra o nome novo nas três.")
            case .insert: return lang.t("The new product goes into `products`. It isn't in this join because no item points at it yet.", "O produto novo entra em `products`. Neste join ele não aparece, porque nenhum item aponta para ele ainda.")
            case .delete: return lang.t("The order leaves `orders` and `items`, and its rows leave the join. Karina is still in `customers`, and the book in `products`.", "O pedido sai de `orders` e de `items`, e as linhas dele saem do join. A Karina continua em `customers`, e o livro em `products`.")
            }
        }
        switch which ?? mishap {
        case .none: return lang.t("Pick a write and repeat it at each step.", "Escolha uma escrita e repita-a em cada passo.")
        case .rename:
            if alone { return lang.t("One row changes, and there is no other copy to disagree with it.", "Muda uma linha, e não há outra cópia para discordar dela.") }
            let copies = sketch.stage == .orders ? (1, 2) : (2, 3)
            return lang.t("`WHERE order_id = 1` changes \(copies.0) of the \(copies.1) copies. The database now holds **two names** for the same email.",
                          "`WHERE order_id = 1` muda \(copies.0) das \(copies.1) cópias. O banco passa a ter **dois nomes** para o mesmo email.")
        case .insert:
            return sketch.acceptsLoneProduct ? lang.t("A product nobody has bought yet is one row in `products`.", "Um produto que ninguém comprou ainda é uma linha em `products`.")
                : lang.t("It doesn't fit: `order_id` would be NULL, and it is part of the key (`23502`).", "Não cabe: `order_id` seria NULL, e ele faz parte da chave (`23502`).")
        case .delete:
            if alone { return lang.t("Only the order and its items leave. Karina and the book stay.", "Saem só o pedido e os itens dele. A Karina e o livro ficam.") }
            return sketch.acceptsLoneProduct ? lang.t("The book stays, but **Karina disappears** with her only order.", "O livro fica, mas **a Karina some** com o seu único pedido.")
                : lang.t("**Karina disappears** from the database along with the order. If these were all the rows, so would the book SKU-025.", "**A Karina some** do banco junto com o pedido. Se estas fossem todas as linhas, o livro SKU-025 sumiria também.")
        }
    }
}

// MARK: The join that makes things up

/// The orders and the customers split by a column, and the rows the join returns.
private struct SpuriousJoinFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var cut = SplitSketch.Cut.city

    var body: some View {
        let sketch = SplitSketch(cut), whole = SplitSketch.whole[cut]!
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Cut on", "Cortar por"), selection: $cut, options: [(.city, lang.t("cut on the city", "cortar pela cidade")), (.email, lang.t("cut on the email", "cortar pelo email"))])
            FigureSteps(notes: (0..<4).map { note(sketch, $0) }, pace: .milliseconds(2800)) { step in
                VStack(spacing: 14) {
                    SideBySide(minimum: 640, spacing: 24) {
                        result(sketch, step)
                        parts(sketch, step)
                    }
                    HStack(spacing: 8) {
                        ScoreTile("\(whole.original)", lang.t("original", "originais"), minimum: 70)
                        ScoreTile("\(whole.rebuilt)", lang.t("rebuilt", "refeitas"), tint: whole.rebuilt == whole.original ? RowInk.kept : RowInk.dropped, minimum: 70)
                        ScoreTile("\(whole.spurious)", lang.t("spurious", "espúrias"), tint: whole.spurious == 0 ? RowInk.kept : RowInk.dropped, minimum: 70)
                        ScoreTile("\(whole.lost)", lang.t("lost", "perdidas"), tint: whole.lost == 0 ? RowInk.kept : RowInk.dropped, minimum: 70)
                    }
                    .opacity(step == 3 ? 1 : 0)
                    .accessibilityHidden(step != 3)
                }
            }
            .id(cut)
        }
    }

    // MARK: As duas partes

    private static let row: CGFloat = 31

    private func parts(_ sketch: SplitSketch, _ step: Int) -> some View {
        let s = scale.figureScale, pitch = Self.row * s, head = 26 * s
        let orders = sketch.orders, customers = sketch.customers
        // The chips on the right sit at the middle of the height of those on the left.
        let drop = CGFloat(orders.count - customers.count) / 2 * pitch
        return GeometryReader { box in
            let left = box.size.width * 0.26, right = box.size.width * 0.78
            ZStack(alignment: .topLeading) {
                FigureTitle(lang.t("orders", "pedidos"), color: RowInk.key).fixedSize().position(x: left, y: 9 * s)
                FigureTitle(lang.t("customers", "clientes"), color: RowInk.left).fixedSize().position(x: right, y: 9 * s)
                ForEach(orders.indices, id: \.self) { i in
                    ForEach(customers.indices, id: \.self) { j in
                        if let key = orders[i].key, key == customers[j].key {
                            let real = SplitSketch.rows[i].customer == customers[j].name
                            Segment(from: CGPoint(x: left, y: head + (CGFloat(i) + 0.5) * pitch), to: CGPoint(x: right, y: head + drop + (CGFloat(j) + 0.5) * pitch))
                                .stroke(real ? RowInk.kept : RowInk.dropped, style: StrokeStyle(lineWidth: 1.6, dash: real ? [] : [4, 3]))
                                .opacity(step >= 2 ? 0.9 : 0)
                        }
                    }
                }
                ForEach(orders.indices, id: \.self) { i in
                    part(orders[i].name, orders[i].key, tint: RowInk.key, nameFirst: true).position(x: left, y: head + (CGFloat(i) + 0.5) * pitch)
                }
                ForEach(customers.indices, id: \.self) { j in
                    part(customers[j].name, customers[j].key, tint: RowInk.left, nameFirst: false).position(x: right, y: head + drop + (CGFloat(j) + 0.5) * pitch)
                }
            }
        }
        .frame(height: head + CGFloat(orders.count) * pitch)
        .opacity(step >= 1 ? 1 : 0)
        .accessibilityHidden(step == 0)
    }

    private func part(_ name: String, _ key: String?, tint: Color, nameFirst: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let bold = Text(name).fontWeight(.bold).foregroundStyle(tint), plain = Text(key ?? "NULL").foregroundStyle(key == nil ? RowInk.null : Theme.text)
        return (nameFirst ? Text("\(bold)  \(plain)") : Text("\(plain)  \(bold)"))
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(tint.opacity(0.12), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.45)))
    }

    // MARK: The result

    private func result(_ sketch: SplitSketch, _ step: Int) -> some View {
        let joined = step >= 2, most = max(SplitSketch(.city).joined.count + SplitSketch(.city).lost.count, SplitSketch.rows.count)
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(joined ? lang.t("the join: \(lang.many(sketch.joined.count, "row", "rows", "linha", "linhas"))", "o join: \(lang.many(sketch.joined.count, "row", "rows", "linha", "linhas"))") : lang.t("the original: 4 rows", "a original: 4 linhas"))
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 5) { ForEach(0..<most, id: \.self) { _ in line(4, "Rio de Janeiro", "Úrsula", .kept) } }.hidden().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    if joined {
                        ForEach(sketch.joined, id: \.self) { line($0.order, $0.key, $0.customer, $0.real ? .kept : .invented) }
                        ForEach(sketch.lost, id: \.self) { line($0.order, "NULL", $0.customer, .lost) }
                    } else {
                        ForEach(SplitSketch.rows, id: \.self) { line($0.order, cut == .city ? $0.city ?? "NULL" : $0.email, $0.customer, .plain) }
                    }
                }
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
    }

    private enum Fate { case plain, kept, invented, lost }

    private func line(_ order: Int, _ key: String, _ customer: String, _ fate: Fate) -> some View {
        let tint = fate == .plain ? Theme.tertiary : fate == .kept ? RowInk.kept : RowInk.dropped
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 8) {
            Group {
                Text("\(order)").fontWeight(.bold).foregroundStyle(RowInk.key).frame(width: 20 * scale.figureScale)
                Text(key).foregroundStyle(key == "NULL" ? RowInk.null : Theme.text).frame(width: 100 * scale.figureScale, alignment: .leading)
                Text(customer).fontWeight(.bold).foregroundStyle(RowInk.left).frame(width: 44 * scale.figureScale, alignment: .leading)
            }
            .strikethrough(fate == .lost)
            Text(fate == .plain ? "" : fate == .kept ? lang.t("happened", "aconteceu") : fate == .invented ? lang.t("never happened", "nunca houve") : lang.t("was lost", "se perdeu"))
                .foregroundStyle(tint)
                .fontWeight(.semibold)
                .frame(width: 88 * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
        .lineLimit(1)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: fate == .invented || fate == .lost ? [3, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: SplitSketch, _ step: Int) -> String {
        let spurious = sketch.joined.count { !$0.real }
        switch (step, cut) {
        case (0, _): return lang.t("Four orders of the chapter. Two customers live in Rio, and Úrsula never told her city.", "Quatro pedidos do capítulo. Dois clientes moram no Rio, e a Úrsula não informou a cidade.")
        case (1, .city): return lang.t("Two tables, and the city is all that ties them together. It isn't the key of either.", "Duas tabelas, e só a cidade as liga. Ela não é chave de nenhuma das duas.")
        case (1, .email): return lang.t("Two tables tied by the email, which is the **key** of the customers.", "Duas tabelas ligadas pelo email, que é a **chave** dos clientes.")
        case (2, .city): return lang.t("Each order in Rio pairs with both customers in Rio: \(spurious) rows that never happened. Úrsula drops out, because NULL doesn't equal NULL.",
                                       "Cada pedido do Rio casa com os dois clientes do Rio: \(spurious) linhas que nunca aconteceram. A Úrsula some, porque NULL não é igual a NULL.")
        case (2, .email): return lang.t("Each order finds exactly one customer. The same four rows come back.", "Cada pedido acha um cliente só. Voltam as mesmas quatro linhas.")
        case (_, .city): return lang.t("All 60 orders of the chapter: more rows came back, and less is known. **Which** pairs were true is what got lost.",
                                       "Os 60 pedidos do capítulo: voltaram mais linhas, e se sabe menos. O que se perdeu foi **quais** pares eram verdade.")
        case (_, .email): return lang.t("All 60 orders of the chapter come back, none extra and none missing.", "Os 60 pedidos do capítulo voltam, sem sobra e sem falta.")
        }
    }
}

// MARK: The closure

/// The twelve attributes: the reader highlights some, and the dependencies highlight the others.
private struct ClosureFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var start: Set<String> = ["order_id"]

    private static let presets: [Set<String>] = [["order_id"], ["sku"], ["customer_email"], ["order_id", "sku"]]

    var body: some View {
        let sketch = ClosureSketch(start: start), steps = sketch.steps
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Start with", "Começar com"), selection: $start.animation(.smooth), options: Self.presets.map { ($0, $0.sorted().joined(separator: ", ")) } + (Self.presets.contains(start) ? [] : [(start, lang.t("your set", "o seu conjunto"))]))
            FigureNote(lang.t("Or click the attributes to build your own set.", "Ou clique nos atributos para montar o seu conjunto."), lines: .center)
            FigureSteps(notes: steps.indices.map { note(sketch, steps, $0) }, pace: .milliseconds(2200)) { step in
                let set = steps[step].set, done = step == steps.count - 1
                VStack(spacing: 14) {
                    FlowLayout(spacing: 6) {
                        ForEach(ClosureSketch.attributes, id: \.self) { chip($0, in: set, new: step > 0 && set.contains($0) && !steps[step - 1].set.contains($0), classified: done && sketch.isSuperkey && start == Set(ClosureSketch.key)) }
                    }
                    .frame(maxWidth: 520 * scale.figureScale)
                    HStack(spacing: 10) {
                        ScoreTile(lang.t("\(set.count) of 12", "\(set.count) de 12"), lang.t("attributes in the closure", "atributos no fecho"), tint: set.count == 12 ? RowInk.kept : RowInk.work)
                        if done && start == Set(ClosureSketch.key) { legend.transition(.opacity) }
                    }
                    TileGrid(minimum: 160) {
                        ForEach(ClosureSketch.dependencies) { card($0, steps, step) }
                    }
                }
            }
            .id(start)
        }
    }

    private func chip(_ name: String, in set: Set<String>, new: Bool, classified: Bool) -> some View {
        let lit = set.contains(name)
        let tint = classified ? color(ClosureSketch.kind(of: name)) : start.contains(name) ? RowInk.key : RowInk.work
        return Button {
            withAnimation(.smooth) { if start.contains(name) { if start.count > 1 { start.remove(name) } } else { start.insert(name) } }
        } label: {
            RowChip(text: name, tint: lit ? tint : Theme.tertiary, look: new || (lit && start.contains(name)) || classified ? .lit : lit ? .idle : .faded).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(lit ? .isSelected : [])
    }

    private func color(_ kind: ClosureSketch.Kind) -> Color {
        switch kind {
        case .key: RowInk.key
        case .whole: RowInk.kept
        case .part: RowInk.right
        case .through: RowInk.work
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach([(ClosureSketch.Kind.whole, lang.t("depends on the whole key", "depende da chave inteira")), (.part, lang.t("on part of it (breaks 2NF)", "de parte dela (viola a 2FN)")), (.through, lang.t("through the email (breaks 3NF)", "através do email (viola a 3FN)"))], id: \.1) { kind, text in
                HStack(spacing: 6) {
                    Circle().fill(color(kind)).frame(width: 8, height: 8)
                    FigureNote(text, color: Theme.text).fixedSize()
                }
            }
        }
    }

    private func card(_ dependency: ClosureSketch.Dependency, _ steps: [(applied: ClosureSketch.Dependency?, set: Set<String>)], _ step: Int) -> some View {
        let now = steps[step].applied?.id == dependency.id, used = steps.prefix(step).contains { $0.applied?.id == dependency.id }
        let ready = steps[step].set.isSuperset(of: dependency.left)
        return FigureTile(tint: now ? RowInk.work : nil) {
            VStack(alignment: .leading, spacing: 4) {
                FigureTitle(dependency.left.joined(separator: ", "), color: now || used || ready ? RowInk.key : Theme.secondary, mono: true)
                FigureNote(lang.t("determines ", "determina ") + dependency.right.map { "`\($0)`" }.joined(separator: ", "), color: now ? Theme.text : Theme.secondary)
                FigureNote(now ? lang.t("**applies now**", "**se aplica agora**") : used ? lang.t("already applied", "já aplicada") : lang.t("waits for the left side", "espera o lado esquerdo"), color: now ? RowInk.work : Theme.secondary)
            }
        }
        .opacity(now || used || ready ? 1 : 0.6)
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: ClosureSketch, _ steps: [(applied: ClosureSketch.Dependency?, set: Set<String>)], _ step: Int) -> String {
        let end = step < steps.count - 1 ? "" : sketch.isSuperkey
            ? lang.t(" All 12 are lit: it is a **superkey**.", " Os 12 estão acesos: é uma **superchave**.")
            : lang.t(" No other dependency adds anything. It stops at \(sketch.closure.count): **not a superkey**.", " Nenhuma outra dependência acrescenta nada. Para em \(sketch.closure.count): **não é superchave**.")
        guard let applied = steps[step].applied else {
            return lang.t("The closure starts with the set itself.", "O fecho começa com o próprio conjunto.") + end
        }
        let left = applied.left.map { "`\($0)`" }
        return (left.count == 1
            ? lang.t("\(left[0]) is lit, so what it determines lights up too.", "\(left[0]) está aceso, então o que ele determina também acende.")
            : lang.t("\(left[0]) and \(left[1]) are both lit, so what they determine together lights up too.", "\(left[0]) e \(left[1]) estão acesos, então o que os dois determinam juntos também acende.")) + end
    }
}

// MARK: 3NF, BCNF and the composite FK

/// The two wrong writes, attempted on each of the three schemas.
private struct TradeoffFigure: View {
    typealias Sketch = SupportSketch

    @Environment(\.appLanguage) private var lang
    @State private var write = Sketch.Write.luana

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Write", "Escrita"), selection: $write.animation(.smooth), options: [
                (.luana, lang.t("Luana in hardware", "Luana em hardware")), (.bianca, lang.t("a second analyst for Ana", "segunda analista para a Ana")),
            ])
            FigureNote(write == .luana
                ? lang.t("Luana works in software. Someone tries to give her Elisa's hardware ticket.", "A Luana é de software. Alguém tenta dar a ela o atendimento de hardware da Elisa.")
                : lang.t("Igor already handles hardware for Ana. Someone tries to add Bianca.", "O Igor já atende a Ana em hardware. Alguém tenta acrescentar a Bianca."), color: Theme.text, lines: .center)
            TileGrid(minimum: 210) { ForEach(Sketch.Schema.allCases, id: \.self) { tile($0) } }
        }
    }

    private func tile(_ schema: Sketch.Schema) -> some View {
        let outcome = Sketch.outcome(write, in: schema)
        return FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                FigureTitle(title(schema))
                VStack(alignment: .leading, spacing: 4) { ForEach(tables(schema), id: \.0) { table($0.0, $0.1) } }
                Label { FigureNote(verdict(outcome, schema), color: Theme.text, reserving: Sketch.Write.allCases.map { verdict(Sketch.outcome($0, in: schema), schema) }) } icon: {
                    Image(systemName: outcome == .accepted ? "exclamationmark.triangle.fill" : "checkmark.shield.fill").accessibilityRemoveTraits(.isSelected).foregroundStyle(outcome == .accepted ? RowInk.dropped : RowInk.kept)
                }
                Spacer(minLength: 0)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 4) {
                    rule(.oneAnalystPerArea, in: schema)
                    rule(.oneAreaPerAnalyst, in: schema)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ schema: Sketch.Schema) -> String {
        switch schema {
        case .third: lang.t("3NF, one table", "3FN, uma tabela")
        case .boyceCodd: lang.t("BCNF, two tables", "BCNF, duas tabelas")
        case .composite: lang.t("Composite FK", "FK composta")
        }
    }

    /// Each table's columns, and how many from the start are the key.
    private func tables(_ schema: Sketch.Schema) -> [(String, [(String, Bool)])] {
        switch schema {
        case .third: [("support", [("customer", true), ("area", true), ("analyst", false)])]
        case .boyceCodd: [("analysts_bcnf", [("analyst", true), ("area", false)]), ("appointments_bcnf", [("customer", true), ("analyst", true)])]
        case .composite: [("analysts", [("analyst", true), ("area", false)]), ("appointments", [("customer", true), ("area", true), ("analyst", false)])]
        }
    }

    private func table(_ name: String, _ columns: [(String, Bool)]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            FigureNote(name)
            FlowLayout(spacing: 4) {
                ForEach(columns, id: \.0) { RowChip(text: $0.0, tint: $0.1 ? RowInk.key : RowInk.left, look: $0.1 ? .lit : .idle) }
            }
        }
    }

    private func verdict(_ outcome: Sketch.Outcome, _ schema: Sketch.Schema) -> String {
        switch outcome {
        case .accepted: lang.t("**accepted**: the rule is broken and no one complains", "**aceita**: a regra quebra e ninguém reclama")
        case .nowhere: lang.t("nowhere to write it: her area is in the other table, once", "não há onde escrever: a área dela está na outra tabela, uma vez só")
        case .rejected("23505"): lang.t("**rejected** by the primary key (`23505`)", "**recusada** pela chave primária (`23505`)")
        case .rejected(let code): lang.t("**rejected** by the FK (`\(code)`): no such pair in `analysts`", "**recusada** pela FK (`\(code)`): o par não existe em `analysts`")
        }
    }

    private func rule(_ rule: Sketch.Rule, in schema: Sketch.Schema) -> some View {
        let holds = Sketch.rules(schema).contains(rule)
        let text = rule == .oneAnalystPerArea ? lang.t("one analyst per customer and area", "um analista por cliente e área") : lang.t("one area per analyst", "uma área por analista")
        return Label { FigureNote(text, color: holds ? Theme.text : Theme.secondary) } icon: {
            Image(systemName: holds ? "checkmark.circle.fill" : "xmark.circle").accessibilityRemoveTraits(.isSelected).foregroundStyle(holds ? RowInk.kept : RowInk.dropped)
        }
    }
}
