/// Which types get into each constraint, and what the function body can do with them. The test
/// compiles all the combinations.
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

    /// The first type in the constraint that can't do the operation.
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

/// The lines of a `const` block with `iota`, and what each one is worth.
package struct IotaSketch: Equatable, Sendable {
    package enum Rule: CaseIterable, Sendable {
        /// `iota`
        case plain
        /// `iota + 1`
        case fromOne
        /// `1 << (10 * iota)`, with the first line discarded
        case bytes
        /// `1 << iota`
        case bits
    }

    package struct Line: Equatable, Sendable {
        /// `_` discards the value.
        package let name: String
        package let iota: Int
        package let value: Int
        package let inserted: Bool
    }

    package let rule: Rule
    package let lines: [Line]

    /// - names: one per line, in order. - inserted: the name that goes in the middle, if one does.
    package init(_ rule: Rule, names: [String], inserted: String? = nil) {
        self.rule = rule
        var all = names
        if let inserted { all.insert(inserted, at: Self.insertion(rule)) }
        lines = all.enumerated().map { index, name in
            Line(name: name, iota: index, value: rule.value(index), inserted: name == inserted)
        }
    }

    /// The line as it is written: only the first (or the second, if the first is discarded) carries
    /// the expression.
    package func written(_ index: Int) -> String {
        let name = lines[index].name
        if rule == .bytes, index == 0 { return "\(name) = iota" }
        return index == (rule == .bytes ? 1 : 0) ? "\(name) = \(rule.expression)" : name
    }

    /// Where the new line goes in: the middle of the block.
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

/// Three options, each in one bit: `Read` is 1, `Write` 2 and `Execute` 4.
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

/// The version of a module that several others require: the highest of the required minimums wins.
package enum VersionSketch {
    /// The published versions of C, all `v1.x`.
    package static let published = [3, 5, 7, 9]

    package static func chosen(_ asks: [Int]) -> Int { asks.max() ?? 0 }
}
