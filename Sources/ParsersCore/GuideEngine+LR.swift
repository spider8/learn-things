import Foundation
import LearnCore

extension GuideEngine {
    /// As tabelas SLR(1) da gramática E / T / F, com recursão à esquerda. Montadas uma vez por
    /// motor; a cópia em Swift fica no cache de `evaluate`.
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

    /// O autômato SLR, que o diagrama LR e as derivações dividem. Fica numa ponte à parte
    /// porque um `const` declarado em duas pontes derrubava a segunda inteira: a que viesse
    /// depois não definia nenhuma das suas funções.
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
    /// Estado de destino do shift.
    public let to: Int?
    /// Regra do reduce.
    public let rule: Int?

    /// Como a tabela escreve a ação: s5, r4, acc.
    public var label: String {
        switch type {
        case .shift: "s\(to ?? 0)"
        case .reduce: "r\(rule ?? 0)"
        case .accept: "acc"
        }
    }
}

public struct SLRTables: Decodable, Sendable {
    /// Um item LR(0): a regra e a posição do ponto no lado direito.
    public struct Item: Decodable, Sendable, Hashable {
        public let rule: Int
        public let dot: Int
    }

    public let terminals: [String]
    public let nonterminals: [String]
    /// A regra 0 é a aumentada, S' → E.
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
        /// nil no fundo da pilha, que só guarda o estado 0.
        public let sym: String?
    }

    public let type: StepKind
    public let msg: String
    public let stack: [Entry]
    /// Uma árvore por símbolo empilhado.
    public let roots: [GuideTree]
    public let pos: Int
    public let state: Int
    /// A célula de ACTION consultada: estado no topo e próximo token.
    public let cell: ParseTableCell<Int>
    /// A célula de GOTO usada depois de um reduce.
    public let gotoCell: ParseTableCell<Int>?
    public let fresh: GuideTree?
}
