import Foundation
import LearnCore

extension GuideEngine {
    /// The SLR(1) tables of the E / T / F grammar, with left recursion. Built once per engine; the
    /// Swift copy stays in `evaluate`'s cache.
    public func slrTables() -> SLRTables? {
        defineLR()
        return try? evaluate("__slrTables()")
    }

    public func lrTrace(_ source: String) throws -> StepTrace<LRStep> {
        defineLR()
        return try evaluate("__trace(Engine.lex(\(Self.literal(source))), (t) => Engine.lrTrace(t, __slr))")
    }

    private func defineLR() {
        define(Self.slrBridge)
        define(Self.lrBridge)
    }

    /// The SLR automaton, shared by the LR diagram and the derivations. It lives in a separate
    /// bridge because a `const` declared in two bridges brought down the whole second one:
    /// whichever came later defined none of its functions.
    static let slrBridge = "const __slr = Engine.buildSLR();"

    private static let lrBridge = """
    function __slrTables() {
      const lr = __slr;
      return {
        terminals: Engine.LR_TERMS,
        nonterminals: Engine.LR_NTS,
        rules: lr.rules.map((r) => ({ lhs: r[0], rhs: r[1], text: Engine.ruleText(r) })),
        states: lr.states.map((items) => items.map(([rule, dot]) => ({ rule, dot }))),
        action: lr.action,
        goto: lr.goto,
        conflicts: lr.conflicts.length,
      };
    }
    """
}

public struct LRAction: Decodable, Sendable, Hashable {
    public enum Kind: String, Decodable, Sendable { case shift, reduce, accept }
    public let type: Kind
    /// The shift's destination state.
    public let to: Int?
    /// The reduce rule.
    public let rule: Int?

    /// As the table writes the action: s5, r4, acc.
    public var label: String {
        switch type {
        case .shift: "s\(to ?? 0)"
        case .reduce: "r\(rule ?? 0)"
        case .accept: "acc"
        }
    }
}

public struct SLRTables: Decodable, Sendable {
    /// An LR(0) item: the rule and the dot's position on the right-hand side.
    public struct Item: Decodable, Sendable, Hashable {
        public let rule: Int
        public let dot: Int
    }

    public let terminals: [String]
    public let nonterminals: [String]
    /// Rule 0 is the augmented one, S' → E.
    public let rules: [ProductionRule]
    public let states: [[Item]]
    public let action: [[String: LRAction]]
    public let goto: [[String: Int]]
    public let conflicts: Int

    public func isComplete(_ item: Item) -> Bool { item.dot == rules[item.rule].rhs.count }
}

public struct LRStep: Decodable, Sendable {
    public struct Entry: Decodable, Sendable, Hashable {
        public let state: Int
        /// nil at the bottom of the stack, which only holds state 0.
        public let sym: String?
    }

    public let type: StepKind
    public let msg: String
    public let stack: [Entry]
    /// One tree per symbol on the stack.
    public let roots: [GuideTree]
    public let pos: Int
    public let state: Int
    /// The ACTION cell looked up: state on top and next token.
    public let cell: ParseTableCell<Int>
    /// The GOTO cell used after a reduce.
    public let gotoCell: ParseTableCell<Int>?
    public let fresh: GuideTree?
}
