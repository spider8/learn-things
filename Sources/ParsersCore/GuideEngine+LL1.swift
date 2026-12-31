import Foundation
import LearnCore

extension GuideEngine {
    /// The LL(1) table of the transformed grammar (E, E', T, T', F), with FIRST and FOLLOW.
    public func ll1Grammar() -> LL1Grammar? {
        define(Self.ll1Bridge)
        return try? evaluate("__ll1Grammar()")
    }

    public func ll1Trace(_ source: String) throws -> StepTrace<LL1Step> {
        define(Self.ll1Bridge)
        return try evaluate("__trace(Engine.lex(\(Self.literal(source))), (t) => Engine.ll1Trace(t, __ll1))")
    }

    // buildLL1 returns functions and Sets; the bridge hands over only the data, already in the guide's order.
    private static let ll1Bridge = """
    const __ll1 = Engine.buildLL1();
    function __ll1Grammar() {
      const ll = __ll1, per = (f) => Object.fromEntries(ll.nts.map((A) => [A, f(A)]));
      return {
        start: ll.start,
        terminals: Engine.LL_TERMS,
        nonterminals: ll.nts,
        rules: ll.rules.map((r) => ({ lhs: r[0], rhs: r[1], text: Engine.ruleText(r) })),
        table: ll.table,
        first: per((A) => [...ll.first[A]]),
        follow: per((A) => [...ll.follow[A]]),
        nullable: per((A) => ll.nullable[A]),
        conflicts: ll.conflicts.length,
      };
    }
    """
}

public struct ProductionRule: Decodable, Sendable, Hashable {
    public let lhs: String
    public let rhs: [String]
    /// "A → α", or "A → ε" when the right-hand side is empty.
    public let text: String

    public var rhsText: String { rhs.isEmpty ? "ε" : rhs.joined(separator: " ") }
}

public struct LL1Grammar: Decodable, Sendable {
    public let start: String
    public let terminals: [String]
    public let nonterminals: [String]
    public let rules: [ProductionRule]
    /// Row (nonterminal) → column (terminal) → rule index.
    public let table: [String: [String: Int]]
    public let first: [String: [String]]
    public let follow: [String: [String]]
    public let nullable: [String: Bool]
    public let conflicts: Int

    public func isNonterminal(_ symbol: String) -> Bool { nonterminals.contains(symbol) }

    public func rule(at row: String, _ column: String) -> ProductionRule? {
        table[row]?[column].map { rules[$0] }
    }

    /// FIRST as the guide shows it: the set, plus ε when the nonterminal vanishes.
    public func firstText(_ nt: String) -> String {
        ((first[nt] ?? []) + (nullable[nt] == true ? ["ε"] : [])).joined(separator: "  ")
    }

    public func followText(_ nt: String) -> String {
        (follow[nt] ?? []).joined(separator: "  ")
    }
}

/// A parse table cell: the row (nonterminal or state) and the column (symbol).
public struct ParseTableCell<Row: Decodable & Sendable & Hashable>: Decodable, Sendable, Hashable {
    public let row: Row
    public let column: String

    public init(row: Row, column: String) {
        self.row = row
        self.column = column
    }

    // The engine stores the cell as the pair [row, column].
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        row = try c.decode(Row.self)
        column = try c.decode(String.self)
    }
}

public struct LL1Step: Decodable, Sendable {
    public let type: StepKind
    public let msg: String
    /// Bottom first: the top is the last one.
    public let stack: [String]
    public let pos: Int
    /// The rules already applied, in leftmost derivation order.
    public let out: [Int]
    /// The cell looked up; nil when the step matches a terminal.
    public let cell: ParseTableCell<String>?
}
