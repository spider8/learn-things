import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapters 13 and 16: the condition that becomes a range of the index, and the one that doesn't.
enum C13QueryFigures: String, FigureGroup {
    case sargableRange = "sargable-range"
    case sargableRewrites = "sargable-rewrites"

    var body: some View {
        switch self {
        case .sargableRange: SargableFigure(cases: SargableCase.filters)
        case .sargableRewrites: SargableFigure(cases: SargableCase.rewrites)
        }
    }
}

private struct SargableFigure: View {
    @Environment(\.appLanguage) private var lang
    let cases: [SargableCase]
    @State private var chosen = 0

    var body: some View {
        let shown = cases[chosen]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Condition", "Condição"), selection: $chosen, options: cases.indices.map { ($0, name(cases[$0])) })
            LiveSQL(shown.sql, reserving: cases.map(\.sql))
            FigureSteps(notes: notes(shown)) { SargableStage(shown: shown, step: $0) }.id(shown.id)
        }
    }

    private func name(_ item: SargableCase) -> String {
        switch item.id {
        case "cast": "created_at::date"
        case "range": lang.t("range", "intervalo")
        case "lower": "lower(email)"
        case "expression": lang.t("index on lower(email)", "índice em lower(email)")
        case "arithmetic": "total * 1.1"
        case "constant": "549 / 1.1"
        case "numeric": "id = 1234.0"
        default: "id = 1234"
        }
    }

    private func notes(_ item: SargableCase) -> [String] {
        let computed = lang.number(item.computed), pages = lang.number(item.pages), kept = lang.number(item.kept)
        let done = item.kept == 1
            ? lang.t("**\(pages) pages** for the one row that was wanted.", "**\(pages) páginas** para a única linha pedida.")
            : lang.t("**\(kept) rows, \(pages) pages**.", "**\(kept) linhas, \(pages) páginas**.")
        guard !item.usesIndex else {
            let question = switch item.id {
            case "range": lang.t("The question is now about the column itself: two instants. The index has them in order.", "A pergunta agora é sobre a própria coluna: dois instantes. O índice os tem em ordem.")
            case "expression": lang.t("This index stores `lower(email)`, already computed, in that order. The question is about exactly that value.", "Este índice guarda o `lower(email)`, já calculado, e nessa ordem. A pergunta é sobre exatamente esse valor.")
            case "constant": lang.t("The arithmetic moved to the other side. `549 / 1.1` is computed once, 499.0909…, and the column is on its own.", "A conta passou para o outro lado. `549 / 1.1` é calculado uma vez, 499,0909…, e a coluna fica sozinha.")
            default: lang.t("The value has the type of the column, and the index is compared with it as it is.", "O valor tem o tipo da coluna, e o índice é comparado com ele como está.")
            }
            let first = item.keys.first { $0.matches }!.key
            return [question,
                    lang.t("One descent finds the first key that fits: `\(first)`.", "Uma descida acha a primeira chave que serve: `\(first)`."),
                    item.match.upperBound == 1
                        ? lang.t("From there the keys are in order, and the scan walks to the end of the index. ", "Dali em diante as chaves estão em ordem, e a leitura anda até o fim do índice. ") + done
                        : lang.t("From there the keys are in order: the scan walks to the first one that no longer fits, and stops. ", "Dali em diante as chaves estão em ordem: a leitura anda até a primeira que não serve mais, e para. ") + done]
        }
        let question = switch item.id {
        case "cast": lang.t("The index has the instants in order. The question is about the **day** of each one, `created_at::date`, and that value is not stored anywhere.", "O índice tem os instantes em ordem. A pergunta é sobre o **dia** de cada um, `created_at::date`, e esse valor não está guardado em lugar nenhum.")
        case "lower": lang.t("The index has the emails as they were written. The question is about `lower(email)`, another text, and the database does not know in which order it would come out.", "O índice tem os emails como foram gravados. A pergunta é sobre `lower(email)`, outro texto, e o banco não sabe em que ordem ele sairia.")
        case "arithmetic": lang.t("The index has the totals in order. The question is about `total * 1.1`. You know the order does not change; the planner does not do algebra.", "O índice tem os totais em ordem. A pergunta é sobre `total * 1.1`. Você sabe que a ordem não muda; o planner não faz álgebra.")
        default: lang.t("`1234.0` is a `numeric`, and there is no operator between `int` and `numeric` in the index. PostgreSQL converts the **column**: `id::numeric`.", "`1234.0` é um `numeric`, e o índice não tem operador entre `int` e `numeric`. O PostgreSQL converte a **coluna**: `id::numeric`.")
        }
        return [question,
                lang.t("What is left is to read the table: for each row, compute the expression and compare.", "Sobra ler a tabela: para cada linha, calcular a expressão e comparar."),
                lang.t("Even after finding what it wants, it cannot stop: for the database, any row ahead may also fit.", "Mesmo depois de achar o que quer, ele não pode parar: para o banco, qualquer linha adiante também pode servir."),
                lang.t("\(computed) computations. ", "\(computed) contas. ") + done]
    }
}

private struct SargableStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shown: SargableCase
    let step: Int

    /// How far through the table, as a fraction, the read has gone.
    private var swept: Double { shown.usesIndex ? 0 : [0, 0.08, min(max(shown.match.upperBound + 0.2, 0.5), 0.9), 1][step] }
    private var found: Bool { shown.usesIndex ? step >= 1 : step >= 2 }
    private var ended: Bool { shown.usesIndex ? step == 2 : step == 3 }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 5) {
                strip(lang.t("index on \(shown.indexed), in order", "índice em \(shown.indexed), em ordem"), tint: AccessInk.index, used: shown.usesIndex) {
                    Ribbon(count: 1000, tint: AccessInk.index, marks: indexMarks, height: 18)
                }
                strip(lang.t("table, \(lang.number(shown.tablePages)) pages", "tabela, \(lang.number(shown.tablePages)) páginas"), tint: AccessInk.table, used: !shown.usesIndex || (ended && !shown.hits.isEmpty)) {
                    Ribbon(count: shown.tablePages, tint: AccessInk.table, marks: tableMarks, height: 18, least: 2)
                }
            }
            keys
            ScoreRow {
                ScoreTile(lang.number(shown.usesIndex ? 0 : Int(swept * Double(shown.computed))), lang.t("computations", "contas feitas"), tint: shown.usesIndex ? AccessInk.kept : AccessInk.wasted)
                ScoreTile(ended ? lang.number(shown.pages) : shown.usesIndex ? (step == 0 ? "0" : "3") : lang.number(Int(swept * Double(shown.pages))), lang.t("pages read", "páginas lidas"), tint: shown.usesIndex ? AccessInk.kept : AccessInk.wasted)
                ScoreTile(ended ? lang.number(shown.kept) : "—", lang.t("rows kept", "linhas que servem"), tint: AccessInk.kept)
            }
            HStack(spacing: 6) {
                KeyChip(shown.node, tint: shown.usesIndex ? AccessInk.indexScan : AccessInk.seqScan, look: .lit)
                KeyChip(shown.usesIndex ? "Index Cond" : "Filter", tint: shown.usesIndex ? AccessInk.indexScan : AccessInk.seqScan)
            }
        }
        .frame(maxWidth: 620 * scale.figureScale)
    }

    private var indexMarks: [Ribbon.Mark] {
        guard shown.usesIndex, step > 0 else { return [] }
        let start = Int(shown.match.lowerBound * 1000), end = max(Int((shown.match.upperBound * 1000).rounded(.up)), start + 1)
        return [.init(range: start..<(ended ? end : start + 1), tint: ended ? AccessInk.kept : AccessInk.now)]
    }

    private var tableMarks: [Ribbon.Mark] {
        let read = Int(swept * Double(shown.tablePages))
        var marks: [Ribbon.Mark] = read > 0 ? [.init(range: 0..<read, tint: AccessInk.wasted.opacity(0.35))] : []
        // The pages with matching rows, among those already read.
        if ended || !shown.usesIndex { marks += shown.hits.filter { shown.usesIndex || $0 < read }.map { .init(range: $0..<($0 + 1), tint: AccessInk.kept) } }
        if !ended, read > 0 { marks.append(.init(range: (read - 1)..<read, tint: AccessInk.now)) }
        return marks
    }

    private func strip(_ title: String, tint: Color, used: Bool, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(title).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(used ? tint : Theme.secondary)
                if !used { Text(lang.t("left out", "fora do plano")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.tertiary) }
            }
            content().opacity(used ? 1 : 0.45)
        }
    }

    /// The keys at the ends of what matches, with the math done for each.
    private var keys: some View {
        FlowLayout(spacing: 7) {
            ForEach(Array(shown.keys.enumerated()), id: \.element) { i, key in
                HStack(alignment: .top, spacing: 6) {
                    if key.gap { Text("…").foregroundStyle(Theme.tertiary).padding(.top, 2) }
                    VStack(spacing: 4) {
                        KeyChip(key.key, tint: tint(key), look: look(key), size: 11)
                        if !shown.usesIndex {
                            Image(systemName: "arrow.down").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(computed(i) ? AccessInk.now : Theme.tertiary).accessibilityHidden(true)
                            KeyChip(computed(i) ? key.value : "?", tint: computed(i) ? (key.matches ? AccessInk.kept : AccessInk.wasted) : Theme.tertiary, look: computed(i) ? (key.matches ? .lit : .plain) : .ghost, size: 11)
                                .frame(minWidth: 0)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Whether the table read has already passed this key.
    private func computed(_ i: Int) -> Bool {
        guard !shown.usesIndex else { return false }
        switch step {
        case 0: return false
        case 1: return i == 0
        case 2: return i < shown.keys.count - (shown.match.upperBound == 1 ? 0 : 1)
        default: return true
        }
    }

    private func tint(_ key: SargableCase.Key) -> Color {
        guard shown.usesIndex else { return AccessInk.table }
        let first = key == shown.keys.first { $0.matches }
        return key.matches && (ended || (found && first)) ? AccessInk.kept : AccessInk.index
    }

    private func look(_ key: SargableCase.Key) -> KeyChip.Look {
        guard shown.usesIndex, found else { return .plain }
        let first = key == shown.keys.first { $0.matches }
        return key.matches ? (ended || first ? .lit : .plain) : .dim
    }
}
