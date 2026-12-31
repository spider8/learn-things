/// Quais tipos entram em cada restrição, e o que o corpo da função pode fazer com eles. O teste compila
/// as combinações todas.
package enum ConstraintSketch: String, CaseIterable, Sendable {
    case any = "any"
    case comparable = "comparable"
    case ordered = "cmp.Ordered"
    case exact = "int | float64"
    case underlying = "~int | ~float64"

    package enum Sample: String, CaseIterable, Sendable {
        case int = "int", float = "float64", dollars = "Dollars", string = "string", bool = "bool"
        case slice = "[]int", function = "func()", structure = "struct{ X int }", any = "any"
    }

    package enum Operation: String, CaseIterable, Sendable { case equal = "==", less = "<", plus = "+", times = "*" }

    package func admits(_ sample: Sample) -> Bool {
        switch self {
        case .any: true
        case .comparable: sample != .slice && sample != .function
        case .ordered: [.int, .float, .dollars, .string].contains(sample)
        case .exact: [.int, .float].contains(sample)
        case .underlying: [.int, .float, .dollars].contains(sample)
        }
    }

    package func allows(_ operation: Operation) -> Bool { blocker(of: operation) == nil }

    /// O primeiro tipo da restrição que não sabe fazer a conta.
    package func blocker(of operation: Operation) -> Sample? {
        Sample.allCases.first { admits($0) && !Self.supports($0, operation, comparableIsEnough: self == .comparable) }
    }

    private static func supports(_ sample: Sample, _ operation: Operation, comparableIsEnough: Bool) -> Bool {
        switch operation {
        case .equal: comparableIsEnough || (sample != .slice && sample != .function)
        case .less: [.int, .float, .dollars, .string].contains(sample)
        case .plus: [.int, .float, .dollars, .string].contains(sample)
        case .times: [.int, .float, .dollars].contains(sample)
        }
    }
}

/// As linhas de um bloco `const` com `iota`, e o que cada uma vale.
package struct IotaSketch: Equatable, Sendable {
    package enum Rule: CaseIterable, Sendable {
        /// `iota`
        case plain
        /// `iota + 1`
        case fromOne
        /// `1 << (10 * iota)`, com a primeira linha descartada
        case bytes
        /// `1 << iota`
        case bits
    }

    package struct Line: Equatable, Sendable {
        /// `_` descarta o valor.
        package let name: String
        package let iota: Int
        package let value: Int
        package let inserted: Bool
    }

    package let rule: Rule
    package let lines: [Line]

    /// - names: um por linha, na ordem. - inserted: o nome que entra no meio, se entra.
    package init(_ rule: Rule, names: [String], inserted: String? = nil) {
        self.rule = rule
        var all = names
        if let inserted { all.insert(inserted, at: Self.insertion(rule)) }
        lines = all.enumerated().map { index, name in
            Line(name: name, iota: index, value: rule.value(index), inserted: name == inserted)
        }
    }

    /// A linha como se escreve: só a primeira (ou a segunda, se a primeira é descartada) traz a conta.
    package func written(_ index: Int) -> String {
        let name = lines[index].name
        if rule == .bytes, index == 0 { return "\(name) = iota" }
        return index == (rule == .bytes ? 1 : 0) ? "\(name) = \(rule.expression)" : name
    }

    /// Onde a linha nova entra: no meio do bloco.
    package static func insertion(_ rule: Rule) -> Int { rule == .bytes ? 2 : 1 }
}

extension IotaSketch.Rule {
    package func value(_ iota: Int) -> Int {
        switch self {
        case .plain: iota
        case .fromOne: iota + 1
        case .bytes: 1 << (10 * iota)
        case .bits: 1 << iota
        }
    }

    package var expression: String {
        switch self {
        case .plain: "iota"
        case .fromOne: "iota + 1"
        case .bytes: "1 << (10 * iota)"
        case .bits: "1 << iota"
        }
    }
}

/// Três opções, cada uma num bit: `Read` vale 1, `Write` 2 e `Execute` 4.
package struct FlagSketch: Equatable, Sendable {
    package enum Operation: String, CaseIterable, Sendable { case or = "|", and = "&", clear = "&^", toggle = "^" }

    package var mine: Int
    package var asked: Int

    package init(mine: Int, asked: Int) {
        self.mine = mine
        self.asked = asked
    }

    package func result(_ operation: Operation) -> Int {
        switch operation {
        case .or: mine | asked
        case .and: mine & asked
        case .clear: mine & ~asked
        case .toggle: mine ^ asked
        }
    }

    package var hasAny: Bool { mine & asked != 0 }
    package var hasAll: Bool { mine & asked == asked }
}

/// A versão de um módulo que vários outros pedem: vale o maior dos mínimos pedidos.
package enum VersionSketch {
    /// As versões publicadas de C, todas `v1.x`.
    package static let published = [3, 5, 7, 9]

    package static func chosen(_ asks: [Int]) -> Int { asks.max() ?? 0 }
}
