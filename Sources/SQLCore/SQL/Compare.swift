import Foundation
import LearnCore

/// The verdict of comparing the user's result with the expected one.
public struct RowComparison: Hashable, Sendable {
    public enum Kind: String, Sendable { case ok, none, cols, names, content, order }

    public var kind: Kind = .ok
    public var reason = ""
    /// The user's extra rows and the missing expected rows (indexes).
    public var extra: [Int] = []
    public var missing: [Int] = []
    public var firstBadRow: Int?
    /// For each extra row that almost matches an expected one: the columns that differ.
    public var userCells: [Int: [Int]] = [:]
    public var expectedCells: [Int: [Int]] = [:]

    public var ok: Bool { kind == .ok }
}

public enum ResultCompare {
    /// Whose result is being compared: the learner's query, or the verification query the grader
    /// runs after their script. The learner didn't write it, and the message says where the column
    /// comes from.
    public enum Source: Sendable { case answer, verification }

    /// Canonical form of a value: numbers by value (10 digits), booleans t/f, NULL on its own.
    public static func canon(_ v: String?) -> String {
        guard let v else { return "\u{0}NULL" }
        if v.range(of: #"^-?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$"#, options: .regularExpression) != nil, let d = Double(v), d.isFinite {
            return "n:" + format(d)
        }
        if v == "t" || v == "true" { return "b:t" }
        if v == "f" || v == "false" { return "b:f" }
        return "s:" + v
    }

    /// Like Number(num.toPrecision(10)) in JS, printed without needless zeros.
    private static func format(_ d: Double) -> String {
        let rounded = Double(String(format: "%.9e", d)) ?? d
        if rounded == rounded.rounded(), abs(rounded) < 1e15 { return String(Int64(rounded)) }
        return String(rounded)
    }

    public static func compare(user: PGResult?, expected: PGResult, ordered: Bool = false, names: Bool = true, source: Source = .answer, language: AppLanguage = .en) -> RowComparison {
        var out = RowComparison()
        guard let user else {
            out.kind = .none
            out.reason = language.t(
                "Your code returned no result rows. The exercise expects a query (or a statement with RETURNING) at the end.",
                "Seu código não devolveu nenhuma linha de resultado. O exercício espera uma consulta (ou um comando com RETURNING) no fim."
            )
            return out
        }
        let en = expected.fields.map(\.name), un = user.fields.map(\.name)
        if un.count != en.count {
            out.kind = .cols
            let columns = language.many(un.count, "column", "columns", "coluna", "colunas")
            out.reason = language.t(
                "Your result has \(columns); expected \(en.count) (\(en.joined(separator: ", "))).",
                "Seu result has \(columns); \(en.count == 1 ? "o esperado é" : "o esperado são") \(en.count) (\(en.joined(separator: ", ")))."
            )
            return out
        }
        if source == .answer, un != en, Set(un).count == un.count, un.sorted() == en.sorted(), names || !sameRows(user, expected) {
            out.kind = .cols
            out.reason = language.t(
                "The columns are in a different order. The expected order is \(en.joined(separator: ", ")).",
                "As colunas estão em outra ordem. A ordem esperada é \(en.joined(separator: ", "))."
            )
            return out
        }
        if names, let bad = en.indices.first(where: { en[$0] != un[$0] }) {
            out.kind = .names
            out.reason = language.t(
                "Column \(bad + 1) should be named \"\(en[bad])\", but is named \"\(un[bad])\". Use an alias with AS.",
                "A coluna \(bad + 1) deveria se chamar \"\(en[bad])\", mas se chama \"\(un[bad])\". Use um alias com AS."
            )
            return out
        }
        let uk = user.rows.map(key), ek = expected.rows.map(key)
        var pool: [String: [Int]] = [:]
        for (i, k) in ek.enumerated() { pool[k, default: []].append(i) }
        for (i, k) in uk.enumerated() {
            if var l = pool[k], !l.isEmpty { l.removeFirst(); pool[k] = l } else { out.extra.append(i) }
        }
        out.missing = pool.values.flatMap { $0 }.sorted()
        if !out.extra.isEmpty || !out.missing.isEmpty {
            out.kind = .content
            let pairs = pairRows(user: user, expected: expected, extra: out.extra, missing: out.missing)
            out.userCells = pairs.user
            out.expectedCells = pairs.expected
            var parts: [String] = []
            if uk.count != ek.count {
                let rows = language.many(uk.count, "row", "rows", "linha", "linhas")
                let wanted = ek.count == 1 ? "o esperado é 1" : "o esperado são \(language.number(ek.count))"
                parts.append(source == .verification
                    ? language.t("The verification query returned \(rows); expected \(language.number(ek.count)).",
                                 "A consulta de verificação devolveu \(rows); \(wanted).")
                    : language.t("Your result has \(rows); expected \(language.number(ek.count)).",
                                 "Seu resultado tem \(rows); \(wanted)."))
            }
            // Each row goes into a single sentence: one that differs in one or two columns isn't
            // also counted as the missing one and the extra one.
            // When the list of columns is the whole result, naming it points to nothing.
            let near = (1...2).contains(pairs.columns.count) && pairs.columns.count < en.count ? pairs.count : 0
            let capped = near > 0 && max(out.extra.count, out.missing.count) > pairLimit
            if near > 0 {
                let columns = pairs.columns.map { "\"\(en[$0])\"" }.joined(separator: language.t(" and ", " e "))
                    + (source == .verification ? language.t(" of the verification query", " da consulta de verificação") : "")
                parts.append((capped ? language.t("At least ", "Pelo menos ") : "")
                    + language.many(near, "row differs", "rows differ", "linha difere", "linhas diferem")
                    + " " + language.noun(pairs.columns.count, "only in column", "only in columns", "só na coluna", "só nas colunas") + " \(columns).")
            }
            let missing = out.missing.count - near, extra = out.extra.count - near
            // Above the cap not all were compared, and the remaining ones may be of the same kind.
            if !capped, missing == extra, missing > 0 {
                parts.append(near > 0
                    ? language.many(missing, "other row has different values.", "other rows have different values.",
                                    "outra linha tem valores diferentes.", "outras linhas têm valores diferentes.")
                    : language.many(missing, "row has different values.", "rows have different values.",
                                    "linha tem valores diferentes.", "linhas têm valores diferentes."))
            } else if !capped {
                if missing > 0 {
                    parts.append(language.many(missing, "expected row is missing.", "expected rows are missing.",
                                               "linha esperada não aparece.", "linhas esperadas não aparecem."))
                }
                if extra > 0 {
                    parts.append(language.many(extra, "row is extra.", "rows are extra.", "linha sobra.", "linhas sobram."))
                }
            }
            out.reason = parts.joined(separator: " ")
            return out
        }
        if ordered, let i = uk.indices.first(where: { uk[$0] != ek[$0] }) {
            out.kind = .order
            out.firstBadRow = i
            out.reason = language.t(
                "The rows are right, but the order is wrong: row \(i + 1) should be different.",
                "As linhas estão certas, mas a ordem não: a linha \(i + 1) deveria ser outra."
            )
            if source == .answer {
                out.reason += language.t(" Check ORDER BY and tie-breaking.", " Confira o ORDER BY e o desempate.")
            }
            return out
        }
        return out
    }

    private static func key(_ row: [String?]) -> String { row.map(canon).joined(separator: "\u{1}") }

    private static func sameRows(_ a: PGResult, _ b: PGResult) -> Bool { a.rows.map(key).sorted() == b.rows.map(key).sorted() }

    /// How many rows from each side go into the pair search, which compares all with all.
    static let pairLimit = 500

    /// Matches each extra row with the most similar expected one (at least half the cells equal)
    /// and records which cells differ.
    static func pairRows(user: PGResult, expected: PGResult, extra: [Int], missing: [Int]) -> (user: [Int: [Int]], expected: [Int: [Int]], count: Int, columns: [Int]) {
        let nc = expected.fields.count
        guard nc >= 2, !extra.isEmpty, !missing.isEmpty else { return ([:], [:], 0, []) }
        let E = Array(extra.prefix(pairLimit)), M = Array(missing.prefix(pairLimit))
        let cu = E.map { user.rows[$0].map(canon) }, ce = M.map { expected.rows[$0].map(canon) }
        let need = max(1, (nc + 1) / 2)
        var cand: [(score: Int, a: Int, b: Int)] = []
        for a in cu.indices {
            for b in ce.indices {
                var same = 0
                for c in 0..<nc where cu[a][c] == ce[b][c] { same += 1 }
                if same >= need, same < nc { cand.append((same * 2 + (cu[a][0] == ce[b][0] ? 1 : 0), a, b)) }
            }
        }
        cand.sort { $0.score != $1.score ? $0.score > $1.score : ($0.a != $1.a ? $0.a < $1.a : $0.b < $1.b) }
        var ua = Set<Int>(), ub = Set<Int>(), cols = Set<Int>()
        var u: [Int: [Int]] = [:], e: [Int: [Int]] = [:]
        var count = 0
        for c in cand where !ua.contains(c.a) && !ub.contains(c.b) {
            ua.insert(c.a)
            ub.insert(c.b)
            let diff = (0..<nc).filter { cu[c.a][$0] != ce[c.b][$0] }
            cols.formUnion(diff)
            u[E[c.a]] = diff
            e[M[c.b]] = diff
            count += 1
        }
        return (u, e, count, cols.sorted())
    }
}
