import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 9: set operations.
enum C09SetFigures: String, FigureGroup {
    case copies = "multiset-copies"
    case exclude = "five-ways-to-exclude"
    case diff = "table-diff"

    var body: some View {
        switch self {
        case .copies: CopiesFigure()
        case .exclude: ExcludeFigure()
        case .diff: DiffFigure()
        }
    }
}

/// The copies of each value in A and in B, one below the other. The operation decides which ones stay.
private struct CopiesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var operation = BagSketch.Operation.except
    @State private var all = true
    @State private var swapped = false
    @State private var counts = [BagSketch.left, BagSketch.right]

    private static let most = 4

    private var sketch: BagSketch { BagSketch(operation, all: all) }
    private var top: [Int] { counts[swapped ? 1 : 0] }
    private var bottom: [Int] { counts[swapped ? 0 : 1] }
    private var results: [Int] { top.indices.map { sketch.copies(top[$0], bottom[$0]) } }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Operação"), selection: $operation, options: BagSketch.Operation.allCases.map { ($0, $0.rawValue) })
            HStack(spacing: 18) {
                FigureCheck("`ALL`", isOn: $all)
                FigureCheck(lang.t("swap the sides", "trocar os lados"), isOn: $swapped)
            }
            FigureSteps(notes: notes, pace: .milliseconds(2600)) { step in
                VStack(spacing: 14) {
                    LiveSQL("SELECT x FROM \(swapped ? "b" : "a") \(sketch.name) SELECT x FROM \(swapped ? "a" : "b")", reserving: ["SELECT x FROM a INTERSECT ALL SELECT x FROM b"])
                    VStack(spacing: 8) { ForEach(BagSketch.values.indices, id: \.self) { value($0, step) } }
                    output.opacity(step == 2 ? 1 : 0).accessibilityHidden(step != 2)
                }
            }
        }
        .animation(.smooth(duration: 0.3), value: [operation.rawValue, "\(all)", "\(swapped)"])
        .animation(.smooth(duration: 0.3), value: counts)
    }

    private func value(_ v: Int, _ step: Int) -> some View {
        let s = scale.figureScale, m = top[v], n = bottom[v]
        return HStack(spacing: 10 * s) {
            VStack(alignment: .leading, spacing: 4) {
                line(swapped ? "B" : "A", v, side: swapped ? 1 : 0, first: true, step)
                line(swapped ? "A" : "B", v, side: swapped ? 0 : 1, first: false, step)
            }
            Text(formula(m, n))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(results[v] > 0 ? RowInk.kept : Theme.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 106 * s, alignment: .leading)
                .opacity(step == 2 ? 1 : 0)
                .accessibilityHidden(step != 2)
        }
        .padding(8)
        .background(Theme.fill.opacity(0.4), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func line(_ name: String, _ v: Int, side: Int, first: Bool, _ step: Int) -> some View {
        let s = scale.figureScale, count = counts[side][v], tint = side == 0 ? RowInk.left : RowInk.right
        let text = BagSketch.values[v].map(String.init) ?? "NULL"
        return HStack(spacing: 4) {
            FigureTitle(name, color: tint, mono: true).frame(width: 14 * s)
            ForEach(0..<Self.most, id: \.self) { copy in
                ValueBox(text: text, tint: tint, look: look(copy, v, first: first, step), width: 36, height: 26, size: 13)
                    .opacity(copy < count ? 1 : 0)
                    .accessibilityHidden(copy >= count)
            }
            button("minus", lang.t("remove a \(text) from \(name)", "tirar um \(text) de \(name)"), off: count == 0) { counts[side][v] -= 1 }
            button("plus", lang.t("add a \(text) to \(name)", "pôr um \(text) em \(name)"), off: count == Self.most) { counts[side][v] += 1 }
        }
    }

    private func button(_ symbol: String, _ label: String, off: Bool, action: @escaping () -> Void) -> some View {
        Button(label, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.system(size: 10 * scale.figureScale, weight: .bold))
            .buttonStyle(.borderless)
            .frame(width: 18 * scale.figureScale, height: 22 * scale.figureScale)
            .contentShape(.rect)
            .disabled(off)
    }

    /// The copy leaves the scene when it lost to a repeat or to its pair on the other side.
    private func look(_ copy: Int, _ v: Int, first: Bool, _ step: Int) -> RowLook {
        let m = top[v], n = bottom[v]
        if step == 0 { return .idle }
        if !all && copy > 0 { return .gone }
        let paired = copy < min(m, n)
        if step == 1 { return paired && operation != .union ? .lit : .idle }
        return switch operation {
        case .union: all || first || m == 0 ? .lit : .gone
        case .intersect: paired && first ? .lit : .gone
        case .except: first && !paired ? .lit : .gone
        }
    }

    private func formula(_ m: Int, _ n: Int) -> String {
        let result = sketch.copies(m, n)
        switch (operation, all) {
        case (.union, true): return "\(m) + \(n) = \(result)"
        case (.intersect, true): return "min(\(m), \(n)) = \(result)"
        case (.except, true): return m >= n ? "\(m) − \(n) = \(result)" : "max(−\(n - m), 0) = 0"
        case (.union, false): return result > 0 ? lang.t("in one: 1", "em um: 1") : lang.t("in none: 0", "em nenhum: 0")
        case (.intersect, false): return result > 0 ? lang.t("in both: 1", "nos dois: 1") : lang.t("not in both: 0", "não nos dois: 0")
        case (.except, false): return result > 0 ? lang.t("only here: 1", "só aqui: 1") : m == 0 ? lang.t("not here: 0", "não está: 0") : lang.t("in the other: 0", "no outro: 0")
        }
    }

    private var output: some View {
        let rows = results.indices.flatMap { v in Array(repeating: BagSketch.values[v].map(String.init) ?? "NULL", count: results[v]) }
        return VStack(spacing: 6) {
            FigureNote(lang.many(rows.count, "row in the result", "rows in the result", "linha no resultado", "linhas no resultado"))
            FlowLayout(spacing: 4) {
                ForEach(rows.indices, id: \.self) { ValueBox(text: rows[$0], tint: RowInk.kept, look: .lit, height: 26, size: 13) }
            }
            .frame(minHeight: 26 * scale.figureScale)
        }
    }

    private var notes: [String] {
        let other = swapped ? "A" : "B"
        let start = lang.t("Two lists with repetitions. Use − and + to change how many copies each one has.", "Duas listas com repetição. Use − e + para mudar quantas cópias cada uma tem.")
        let compare: String = switch (operation, all) {
        case (.union, true): lang.t("With `ALL`, the union compares nothing: it only puts one list after the other.", "Com `ALL`, a união não compara nada: só põe uma lista depois da outra.")
        case (_, true): lang.t("With `ALL`, equal copies pair up **one by one**, and `NULL` pairs with `NULL`.", "Com `ALL`, as cópias iguais formam pares **uma a uma**, e `NULL` faz par com `NULL`.")
        case (_, false): lang.t("Without `ALL`, only one copy of each value counts on each side.", "Sem `ALL`, só conta uma cópia de cada valor em cada lado.")
        }
        // The value for which removing duplicates from EXCEPT ALL would give a different answer.
        let trap = top.indices.first { bottom[$0] > 0 && top[$0] > bottom[$0] }.map { BagSketch.values[$0].map(String.init) ?? "NULL" }
        let end: String = switch (operation, all) {
        case (.union, true): lang.t("Every copy stays: **m + n**.", "Todas as cópias ficam: **m + n**.")
        case (.union, false): lang.t("One row for each value that is on at least one side.", "Uma linha para cada valor que está em pelo menos um lado.")
        case (.intersect, true): lang.t("Each pair becomes one row: **min(m, n)**.", "Cada par vira uma linha: **min(m, n)**.")
        case (.intersect, false): lang.t("One row for each value that is on both sides.", "Uma linha para cada valor que está nos dois lados.")
        case (.except, true): lang.t("The copies left without a pair stay: **m − n**, never below zero.", "Ficam as cópias que sobraram sem par: **m − n**, nunca abaixo de zero.")
        case (.except, false):
            trap.map { lang.t("A single \($0) in \(other) removes every \($0). `EXCEPT ALL` would leave some: `EXCEPT` **is not** `EXCEPT ALL` without repetitions.", "Um só \($0) em \(other) apaga todos. O `EXCEPT ALL` deixaria sobrar: o `EXCEPT` **não é** o `EXCEPT ALL` sem repetições.") }
                ?? lang.t("One row for each value that doesn't exist in \(other).", "Uma linha para cada valor que não existe em \(other).")
        }
        return [start, compare, end]
    }
}

/// The same two lists in the five forms: each row shows which items of A came out.
private struct ExcludeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var nullInB = true
    @State private var nullInA = true

    var body: some View {
        let a = ExcludeSketch.left.filter { $0 != nil || nullInA }, b = ExcludeSketch.right.filter { $0 != nil || nullInB }
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                FigureCheck(lang.t("`NULL` in A", "`NULL` em A"), isOn: $nullInA)
                FigureCheck(lang.t("`NULL` in B", "`NULL` em B"), isOn: $nullInB)
            }
            HStack(spacing: 6) {
                FigureTitle("B", color: RowInk.right, mono: true)
                ForEach(b.indices, id: \.self) { ValueBox(text: text(b[$0]), tint: RowInk.right, width: 38, height: 26, size: 13) }
            }
            Grid(horizontalSpacing: 5, verticalSpacing: 6) {
                GridRow {
                    FigureTitle("A", color: RowInk.left, mono: true).gridColumnAlignment(.leading)
                    ForEach(slots, id: \.self) { i in
                        ValueBox(text: text(ExcludeSketch.left[i]), tint: RowInk.left, width: 38, height: 26, size: 13).opacity(i < a.count ? 1 : 0).accessibilityHidden(i >= a.count)
                    }
                }
                ForEach(ExcludeSketch.allCases, id: \.self) { form in
                    let kept = form.kept(a, b)
                    GridRow {
                        Text(form.rawValue)
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 145 * scale.figureScale, alignment: .leading)
                        ForEach(slots, id: \.self) { i in
                            ValueBox(text: text(ExcludeSketch.left[i]), tint: kept.contains(i) ? RowInk.kept : Theme.tertiary, look: kept.contains(i) ? .lit : .gone, width: 38, height: 26, size: 13)
                                .opacity(i < a.count ? 1 : 0)
                                .accessibilityHidden(i >= a.count)
                                .accessibilityValue(kept.contains(i) ? lang.t("in the result", "no resultado") : lang.t("out", "fora"))
                        }
                    }
                }
            }
            .frame(maxWidth: 440 * scale.figureScale)
            FigureNote(note(nullInA, nullInB), reserving: [note(true, true), note(true, false), note(false, true), note(false, false)], lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.25), value: [nullInA, nullInB])
    }

    private var slots: Range<Int> { ExcludeSketch.left.indices }
    private func text(_ value: Int?) -> String { value.map(String.init) ?? "NULL" }

    private func note(_ inA: Bool, _ inB: Bool) -> String {
        switch (inA, inB) {
        case (true, true): lang.t("`EXCEPT` cancels the `NULL` in A with the one in B. `NOT EXISTS` and `LEFT JOIN` never find a pair for it, and keep it. `NOT IN` returns **nothing**.", "O `EXCEPT` cancela o `NULL` de A com o de B. O `NOT EXISTS` e o `LEFT JOIN` nunca acham par para ele, e o mantêm. O `NOT IN` devolve **nada**.")
        case (false, true): lang.t("A no longer has a `NULL`, and `NOT IN` is still empty: the `NULL` in B is enough.", "A não tem mais `NULL`, e o `NOT IN` continua vazio: basta o `NULL` de B.")
        case (true, false): lang.t("Without a `NULL` in B, the `NULL` in A comes out in every form except `NOT IN`, where `NULL <> 2` is not true.", "Sem `NULL` em B, o `NULL` de A sai em todas as formas, menos no `NOT IN`, onde `NULL <> 2` não é verdadeiro.")
        case (false, false): lang.t("Without any `NULL`, only the repetition is left: `EXCEPT` returns a single 1, and the other four agree.", "Sem nenhum `NULL`, só resta a repetição: o `EXCEPT` devolve um 1 só, e as outras quatro concordam.")
        }
    }
}

/// The ten rows that change between the two catalogs, as seen by each method.
private struct DiffFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var method = DiffSketch.Method.old
    @State private var width: CGFloat = 560

    private typealias Placed = (version: DiffSketch.Version, row: Int)

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Method", "Método"), selection: $method, options: [
                (.old, "v1 EXCEPT v2"), (.new, "v2 EXCEPT v1"), (.both, lang.t("both", "os dois")),
                (.byID, lang.t("FULL JOIN on id", "FULL JOIN por id")), (.byName, lang.t("FULL JOIN on name", "FULL JOIN por nome")),
            ])
            rows
            ScoreTile("\(DiffSketch.count(method))", lang.t("rows in the result", "linhas no resultado"), tint: RowInk.kept)
            FigureNote(note(method), reserving: DiffSketch.Method.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.45), value: method)
    }

    private var joins: Bool { method == .byID || method == .byName }

    private var rows: some View {
        let s = scale.figureScale, middle = 70 * s, wide = (width - middle) / 2
        // When narrow, the name or the values of some products take two lines.
        let tall = (wide < 205 * s ? 56 : 40) * s, pairs = DiffSketch.pairs(byName: method == .byName)
        let old: [Placed] = pairs.enumerated().compactMap { i, pair in pair.old.map { ($0, i) } }
        let new: [Placed] = pairs.enumerated().compactMap { i, pair in pair.new.map { ($0, i) } }
        return VStack(spacing: 6) {
            HStack {
                FigureTitle("v1: products", color: RowInk.left, mono: true)
                Spacer()
                FigureTitle("v2: products_v2", color: RowInk.right, mono: true)
            }
            GeometryReader { box in
                let y = { (row: Int) in (CGFloat(row) + 0.5) * tall }
                ZStack {
                    ForEach(old, id: \.version.id) { item in
                        tile(item.version, RowInk.left, on: method != .new).frame(width: wide, height: tall - 5).position(x: wide / 2, y: y(item.row))
                    }
                    ForEach(new, id: \.version.id) { item in
                        tile(item.version, RowInk.right, on: method != .old).frame(width: wide, height: tall - 5).position(x: box.size.width - wide / 2, y: y(item.row))
                    }
                    ForEach(pairs.indices, id: \.self) { i in
                        FigureTitle(name(pairs[i].change), color: tint(pairs[i].change))
                            .fixedSize()
                            .position(x: box.size.width / 2, y: y(i))
                            .opacity(joins ? 1 : 0)
                            .accessibilityHidden(!joins)
                    }
                }
            }
            .frame(height: CGFloat(pairs.count) * tall)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .frame(maxWidth: 560 * s)
    }

    private func tile(_ version: DiffSketch.Version, _ ink: Color, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 1) {
            Text("\(Text("\(version.id)").foregroundStyle(RowInk.key).fontWeight(.bold)) \(version.name)").font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.text)
            Text(version.shown.joined(separator: ", ")).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .lineLimit(2)
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(ink.opacity(on ? 0.16 : 0.03), in: shape)
        .overlay(shape.strokeBorder(ink.opacity(on ? 0.6 : 0.2)))
        .opacity(on ? 1 : 0.45)
        .accessibilityElement(children: .combine)
        .accessibilityValue(on ? lang.t("in the result", "no resultado") : lang.t("out", "fora"))
    }

    private func name(_ change: DiffSketch.Change) -> String {
        switch change {
        case .altered: lang.t("changed", "alterado")
        case .removed: lang.t("removed", "removido")
        case .inserted: lang.t("inserted", "inserido")
        }
    }

    private func tint(_ change: DiffSketch.Change) -> Color {
        switch change {
        case .altered: RowInk.work
        case .removed: RowInk.dropped
        case .inserted: RowInk.kept
        }
    }

    private func note(_ method: DiffSketch.Method) -> String {
        switch method {
        case .old: lang.t("The rows of the old catalog that don't exist, identical, in the new one. It mixes **removed** and **changed** products and doesn't say which is which.", "As linhas do catálogo antigo que não existem, idênticas, no novo. Mistura **removidos** e **alterados**, e não diz qual é qual.")
        case .new: lang.t("The other direction: it mixes **inserted** products with the new version of the **changed** ones.", "O outro sentido: mistura os **inseridos** com a versão nova dos **alterados**.")
        case .both: lang.t("The symmetric difference. The six changed products come out **twice**, once per version.", "A diferença simétrica. Os seis produtos alterados saem **duas vezes**, uma por versão.")
        case .byID: lang.t("One row per key, already classified: 6 changed, 2 removed and 2 inserted.", "Uma linha por chave, já classificada: 6 alterados, 2 removidos e 2 inseridos.")
        case .byName: lang.t("With the name as the key, 14 and 36 become the **same product**, changed. The renamed Duna becomes one removed and one inserted.", "Com o nome como chave, o 14 e o 36 viram o **mesmo produto**, alterado. O Duna, renomeado, vira um removido e um inserido.")
        }
    }
}
