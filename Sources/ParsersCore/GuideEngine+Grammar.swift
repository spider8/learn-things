import Foundation
import LearnCore

/// The same input as a concrete tree (the expr / term / factor grammar taken literally) and as an
/// abstract tree.
public struct SyntaxTreePair: Decodable, Sendable {
    public let cst: GuideTree
    public let ast: GuideTree
}

/// One of the readings of an ambiguous text `a o1 b o2 c`.
public struct AmbiguousReading: Decodable, Sendable {
    /// The text with the parentheses this reading implies.
    public let text: String
    public let tree: GuideTree
    /// The value already formatted in pt-BR.
    public let value: String
}

extension GuideEngine {
    public func syntaxTrees(_ source: String) throws -> SyntaxTreePair {
        define(Self.grammarBridge)
        return try evaluate("__syntaxTrees(\(Self.literal(source)))")
    }

    /// The two readings of `a o1 b o2 c`: grouping to the left and grouping to the right.
    public func readings(_ a: Int, _ o1: String, _ b: Int, _ o2: String, _ c: Int) throws -> [AmbiguousReading] {
        define(Self.grammarBridge)
        let args = [Self.literal(a), Self.literal(o1), Self.literal(b), Self.literal(o2), Self.literal(c)]
        return try evaluate("__readings(\(args.joined(separator: ", ")))")
    }

    /// The simplified ESTree AST for `let total = price * (1 + rate);`.
    public func journeyTree() throws -> GuideTree {
        define(Self.grammarBridge)
        return try evaluate("__journeyTree")
    }

    // The fixed tree is created only once, to keep the same ids across calls.
    private static let grammarBridge = """
    const __journeyTree = (() => {
      const id = (name) => ({ tag: 'Identifier', label: name, kind: 'id' });
      return {
        tag: 'VariableDeclaration', label: 'let', kind: 'kw', children: [
          id('total'),
          { tag: 'BinaryExpression', label: '*', kind: 'op', children: [
            id('price'),
            { tag: 'BinaryExpression', label: '+', kind: 'op', children: [{ tag: 'Literal', label: '1', kind: 'num' }, id('rate')] },
          ] },
        ],
      };
    })();
    function __syntaxTrees(src) {
      const toks = Engine.lex(src);
      return { cst: Engine.cst(toks), ast: Engine.astToTree(Engine.pratt(toks)) };
    }
    function __readings(a, o1, b, o2, c) {
      const num = (v) => ({ type: 'num', value: v, text: String(v) });
      const L = { type: 'bin', op: o2, left: { type: 'bin', op: o1, left: num(a), right: num(b) }, right: num(c) };
      const R = { type: 'bin', op: o1, left: num(a), right: { type: 'bin', op: o2, left: num(b), right: num(c) } };
      return [
        { text: `(${a} ${o1} ${b}) ${o2} ${c}`, tree: Engine.astToTree(L), value: __fmt(Engine.evalAst(L)) },
        { text: `${a} ${o1} (${b} ${o2} ${c})`, tree: Engine.astToTree(R), value: __fmt(Engine.evalAst(R)) },
      ];
    }
    """
}
