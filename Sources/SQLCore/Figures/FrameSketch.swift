import Foundation

/// A moldura de uma função de janela, calculada como o manual a define: as linhas já em ordem, a
/// unidade do deslocamento, os dois limites e o que o `EXCLUDE` tira depois.
package struct FrameSketch: Equatable, Sendable {
    package enum Unit: String, CaseIterable, Sendable { case rows = "ROWS", range = "RANGE", groups = "GROUPS" }

    package enum Bound: Hashable, Sendable {
        case unboundedPreceding, preceding(Int), currentRow, following(Int), unboundedFollowing
    }

    package enum Exclude: String, CaseIterable, Sendable {
        case noOthers = "NO OTHERS", currentRow = "CURRENT ROW", group = "GROUP", ties = "TIES"
    }

    package enum Function: String, CaseIterable, Sendable { case sum, avg, firstValue = "first_value", lastValue = "last_value" }

    /// O valor do `ORDER BY` de cada linha, crescente, e o que a função soma. Inteiros: dias e centavos.
    package let keys: [Int]
    package let values: [Int]
    package var unit: Unit
    package var start: Bound
    package var end: Bound
    package var exclude: Exclude

    package init(keys: [Int], values: [Int]? = nil, unit: Unit = .rows, start: Bound = .preceding(1), end: Bound = .currentRow, exclude: Exclude = .noOthers) {
        self.keys = keys
        self.values = values ?? keys
        self.unit = unit
        self.start = start
        self.end = end
        self.exclude = exclude
    }

    /// O grupo de empate de cada linha, a partir de 0.
    package var groups: [Int] {
        var group = -1
        return keys.indices.map { i in
            if i == 0 || keys[i] != keys[i - 1] { group += 1 }
            return group
        }
    }

    /// Os dois limites da moldura na régua da unidade: posição da linha, valor ou grupo. Nulo é sem limite.
    package func limits(of row: Int) -> (from: Int?, to: Int?) {
        let here = position(row)
        func place(_ bound: Bound) -> Int? {
            switch bound {
            case .unboundedPreceding, .unboundedFollowing: nil
            case .preceding(let n): here - n
            case .currentRow: here
            case .following(let n): here + n
            }
        }
        return (place(start), place(end))
    }

    /// Onde a linha está na régua da unidade.
    package func position(_ row: Int) -> Int {
        switch unit {
        case .rows: row
        case .range: keys[row]
        case .groups: groups[row]
        }
    }

    /// As linhas dentro dos limites, antes do `EXCLUDE`.
    package func bounded(_ row: Int) -> [Int] {
        let (from, to) = limits(of: row)
        return keys.indices.filter { position($0) >= from ?? .min && position($0) <= to ?? .max }
    }

    /// As linhas que a função enxerga.
    package func frame(of row: Int) -> [Int] {
        bounded(row).filter { other in
            switch exclude {
            case .noOthers: true
            case .currentRow: other != row
            case .group: keys[other] != keys[row]
            case .ties: other == row || keys[other] != keys[row]
            }
        }
    }

    /// O resultado para a linha; nulo é `NULL`, de uma moldura vazia.
    package func result(_ function: Function, of row: Int) -> Double? {
        let seen = frame(of: row).map { Double(values[$0]) }
        return switch function {
        case .sum: seen.isEmpty ? nil : seen.reduce(0, +)
        case .avg: seen.isEmpty ? nil : seen.reduce(0, +) / Double(seen.count)
        case .firstValue: seen.first
        case .lastValue: seen.last
        }
    }

    /// A moldura em SQL. - offset: como escrever um deslocamento (`1`, `interval '6 days'`).
    package func clause(offset: (Int) -> String = { "\($0)" }) -> String {
        func text(_ bound: Bound) -> String {
            switch bound {
            case .unboundedPreceding: "UNBOUNDED PRECEDING"
            case .preceding(let n): "\(offset(n)) PRECEDING"
            case .currentRow: "CURRENT ROW"
            case .following(let n): "\(offset(n)) FOLLOWING"
            case .unboundedFollowing: "UNBOUNDED FOLLOWING"
            }
        }
        return "\(unit.rawValue) BETWEEN \(text(start)) AND \(text(end))" + (exclude == .noOthers ? "" : " EXCLUDE \(exclude.rawValue)")
    }

    // MARK: Os dois exemplos do capítulo 8

    /// `x` do exemplo c08-x13.
    package static let ties = [1, 2, 2, 3, 5]

    /// As vendas de 4 a 19 de janeiro em `c08.vendas_diarias`: o dia do mês e a receita em centavos.
    package static let sales: [(day: Int, cents: Int)] = [
        (4, 359_174), (5, 18_706), (7, 637_054), (10, 52_876), (12, 118_128), (13, 14_900), (17, 84_506), (18, 905_808), (19, 365_208),
    ]
}
