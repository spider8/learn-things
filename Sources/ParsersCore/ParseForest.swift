import LearnCore

/// A floresta de `n + n + … + n` na gramática `S → S "+" S | n`: um nó por trecho que começa e
/// termina num `n`, e, em cada nó, uma alternativa por `+` em que o trecho pode ser cortado.
/// As posições são de token: o trecho 0–3 é `n + n`.
public struct ParseForest: Sendable, Hashable {
    public struct Span: Hashable, Sendable {
        public let start: Int
        public let end: Int

        public init(_ start: Int, _ end: Int) {
            self.start = start
            self.end = end
        }

        /// Quantos `n` o trecho tem.
        public var operands: Int { (end - start + 1) / 2 }
        public var isLeaf: Bool { operands == 1 }
    }

    /// Uma forma de montar o nó: o `+` em que ele é cortado.
    public struct Cut: Hashable, Sendable {
        public let plus: Int
        public let left: Span
        public let right: Span
    }

    /// Uma árvore: em cada nó dela, o corte escolhido.
    public typealias Tree = [Span: Cut?]

    public let operands: Int
    public var root: Span { Span(0, 2 * operands - 1) }

    public init(operands: Int) { self.operands = operands }

    /// Os nós por tamanho, dos que têm um `n` até a raiz.
    public var levels: [[Span]] {
        (1...operands).map { size in
            (0...(operands - size)).map { Span(2 * $0, 2 * ($0 + size) - 1) }
        }
    }

    public var nodeCount: Int { operands * (operands + 1) / 2 }

    public func cuts(of span: Span) -> [Cut] {
        stride(from: span.start + 1, to: span.end, by: 2).map {
            Cut(plus: $0, left: Span(span.start, $0), right: Span($0 + 1, span.end))
        }
    }

    /// Todas as árvores, a mais inclinada para a direita primeiro.
    public var trees: [Tree] { trees(of: root) }

    private func trees(of span: Span) -> [Tree] {
        guard !span.isLeaf else { return [[span: nil]] }
        return cuts(of: span).flatMap { cut in
            trees(of: cut.left).flatMap { left in
                trees(of: cut.right).map { right in
                    var tree = left.merging(right) { a, _ in a }
                    tree[span] = .some(cut)
                    return tree
                }
            }
        }
    }

    /// A árvore que sai de uma escolha por nó. Só os nós alcançados a partir da raiz entram.
    public func tree(choosing choices: [Span: Int]) -> Tree {
        var tree: Tree = [:]
        func walk(_ span: Span) {
            guard !span.isLeaf else { tree[span] = .some(nil); return }
            let all = cuts(of: span)
            let cut = all[min(choices[span] ?? all.count - 1, all.count - 1)]
            tree[span] = .some(cut)
            walk(cut.left)
            walk(cut.right)
        }
        walk(root)
        return tree
    }

    /// Quantas árvores cabem em `n` operandos: o número de Catalan de `n − 1`.
    public static func treeCount(operands: Int) -> Int {
        (1..<max(operands, 1)).reduce(1) { $0 * 2 * (2 * $1 - 1) / ($1 + 1) }
    }

    /// A árvore por extenso, com parênteses em cada soma de dentro.
    public func text(of tree: Tree) -> String {
        func write(_ span: Span) -> String {
            guard let cut = tree[span] ?? nil else { return "n" }
            let inner = "\(write(cut.left)) + \(write(cut.right))"
            return span == root ? inner : "(\(inner))"
        }
        return write(root)
    }
}
