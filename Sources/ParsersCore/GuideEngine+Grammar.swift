import Foundation
import LearnCore

/// A mesma entrada como árvore concreta (a gramática expr / term / factor ao pé da letra) e
/// como árvore abstrata.
public struct SyntaxTreePair: Decodable, Sendable {
    public let cst: GuideTree
    public let ast: GuideTree
}

/// Uma das leituras de um texto ambíguo `a o1 b o2 c`.
public struct AmbiguousReading: Decodable, Sendable {
    /// O texto com os parênteses que essa leitura põe.
    public let text: String
    public let tree: GuideTree
    /// O valor já formatado em pt-BR.
    public let value: String
}

extension GuideEngine {
    public func syntaxTrees(_ source: String) throws -> SyntaxTreePair {
        define(Self.grammarBridge)
        return try evaluate("__syntaxTrees(\(Self.literal(source)))")
    }

    /// As duas leituras de `a o1 b o2 c`: agrupando à esquerda e agrupando à direita.
    public func readings(_ a: Int, _ o1: String, _ b: Int, _ o2: String, _ c: Int) throws -> [AmbiguousReading] {
        define(Self.grammarBridge)
        let args = [Self.literal(a), Self.literal(o1), Self.literal(b), Self.literal(o2), Self.literal(c)]
        return try evaluate("__readings(\(args.joined(separator: ", ")))")
    }

    /// The simplified ESTree AST for `let total = price * (1 + rate);` (or `preco`/`taxa` in PT).
    public func journeyTree() throws -> GuideTree {
        define(Self.grammarBridge)
        return try evaluate("__journeyTree(Engine.getLang())")
    }

    // A árvore fixa é criada uma vez só, para manter os mesmos ids entre chamadas.
    private static let grammarBridge = """
    const __journeyTrees = {};
    function __journeyTree(lang) {
      const key = lang === 'pt' ? 'pt' : 'en';
      if (__journeyTrees[key]) return __journeyTrees[key];
      const id = (name) => ({ tag: 'Identifier', label: name, kind: 'id' });
      const tree = {
        tag: 'VariableDeclaration', label: 'let', kind: 'kw', children: [
          id('total'),
          { tag: 'BinaryExpression', label: '*', kind: 'op', children: [
            id(key === 'pt' ? 'preco' : 'price'),
            { tag: 'BinaryExpression', label: '+', kind: 'op', children: [{ tag: 'Literal', label: '1', kind: 'num' }, id(key === 'pt' ? 'taxa' : 'rate')] },
          ] },
        ],
      };
      __journeyTrees[key] = tree;
      return tree;
    }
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
