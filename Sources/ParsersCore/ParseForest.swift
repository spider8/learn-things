import LearnCore

/// The forest of `n + n + … + n` in the grammar `S → S "+" S | n`: one node per span that starts
/// and ends on an `n`, and, in each node, one alternative per `+` where the span can be cut.
/// Positions are token positions: span 0–3 is `n + n`.
public struct ParseForest: Sendable, Hashable {
    public struct Span: Hashable, Sendable {
        public let start: Int
        public let end: Int

        public init(_ start: Int, _ end: Int) {
            self.start = start
            self.end = end
        }

        /// How many `n` the span has.
        public var operands: Int { (end - start + 1) / 2 }
        public var isLeaf: Bool { operands == 1 }
    }

    /// One way to build the node: the `+` where it is cut.
    public struct Cut: Hashable, Sendable {
        public let plus: Int
        public let left: Span
        public let right: Span
    }

    /// A tree: in each of its nodes, the chosen cut.
    public typealias Tree = [Span: Cut?]

    public let operands: Int
    public var root: Span { Span(0, 2 * operands - 1) }

    public init(operands: Int) { self.operands = operands }

    /// The nodes by size, from those with one `n` up to the root.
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

    /// All the trees, the most right-leaning first.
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

    /// The tree that comes out of one choice per node. Only nodes reached from the root go in.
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

    /// How many trees fit in `n` operands: the Catalan number of `n − 1`.
    public static func treeCount(operands: Int) -> Int {
        (1..<max(operands, 1)).reduce(1) { $0 * 2 * (2 * $1 - 1) / ($1 + 1) }
    }

    /// The tree written out, with parentheses around each inner sum.
    public func text(of tree: Tree) -> String {
        func write(_ span: Span) -> String {
            guard let cut = tree[span] ?? nil else { return "n" }
            let inner = "\(write(cut.left)) + \(write(cut.right))"
            return span == root ? inner : "(\(inner))"
        }
        return write(root)
    }
}
