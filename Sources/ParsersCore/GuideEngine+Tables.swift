import LearnCore

/// The SLR(1) tables of any grammar, with conflicts: in a contested cell, `action` holds the first
/// action and `conflicts` the others.
public struct ParserTables: Decodable, Sendable {
    public struct Conflict: Decodable, Sendable, Hashable {
        public let state: Int
        public let term: String
        /// The action left out of the cell.
        public let b: LRAction
    }

    /// Rule 0 is the augmented one, S' → start.
    public let rules: [ProductionRule]
    public let action: [[String: LRAction]]
    public let goto: [[String: Int]]
    public let conflicts: [Conflict]

    public var stateCount: Int { action.count }

    /// All the actions of a cell, the shift first.
    public func actions(in state: Int, on term: String) -> [LRAction] {
        guard let first = action[state][term] else { return [] }
        return [first] + conflicts.filter { $0.state == state && $0.term == term }.map(\.b)
    }
}

extension GuideEngine {
    /// The ambiguous grammar of the GLR figures: `E → E "+" E | E "*" E | num`.
    public static let ambiguousSums: [[String]] = [["S'", "E"], ["E", "E", "+", "E"], ["E", "E", "*", "E"], ["E", "num"]]

    /// Builds the automaton of `rules`, each one the left-hand side followed by the right-hand side.
    public func automaton(_ rules: [[String]]) throws -> ParserTables {
        define(Self.automatonBridge)
        return try evaluate("__automaton(\(Self.literal(rules)))")
    }

    private static let automatonBridge = """
    function __automaton(rules) {
      const lr = Engine.buildSLR(rules.map(([lhs, ...rhs]) => [lhs, rhs]));
      return {
        rules: lr.rules.map((r) => ({ lhs: r[0], rhs: r[1], text: Engine.ruleText(r) })),
        action: lr.action,
        goto: lr.goto,
        conflicts: lr.conflicts,
      };
    }
    """
}
