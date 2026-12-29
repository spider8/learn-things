import LearnCore

/// As tabelas SLR(1) de uma gramática qualquer, com os conflitos: numa célula disputada,
/// `action` traz a primeira ação e `conflicts` as outras.
public struct ParserTables: Decodable, Sendable {
    public struct Conflict: Decodable, Sendable, Hashable {
        public let state: Int
        public let term: String
        /// A ação que ficou de fora da célula.
        public let b: LRAction
    }

    /// A regra 0 é a aumentada, S' → início.
    public let rules: [ProductionRule]
    public let action: [[String: LRAction]]
    public let goto: [[String: Int]]
    public let conflicts: [Conflict]

    public var stateCount: Int { action.count }

    /// Todas as ações de uma célula, a de empilhar primeiro.
    public func actions(in state: Int, on term: String) -> [LRAction] {
        guard let first = action[state][term] else { return [] }
        return [first] + conflicts.filter { $0.state == state && $0.term == term }.map(\.b)
    }
}

extension GuideEngine {
    /// A gramática ambígua das figuras de GLR: `E → E "+" E | E "*" E | num`.
    public static let ambiguousSums: [[String]] = [["S'", "E"], ["E", "E", "+", "E"], ["E", "E", "*", "E"], ["E", "num"]]

    /// Monta o autômato de `rules`, cada uma o lado esquerdo seguido do direito.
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
