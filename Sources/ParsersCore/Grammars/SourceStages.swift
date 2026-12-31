import Foundation
import LearnCore

/// `total = 2 * (3 + 4)` in the five forms it takes through a compiler, with the wire that links
/// each piece to the same piece in the others.
public enum SourceStages {
    public static let source = "total = 2 * (3 + 4)"

    public struct Token: Sendable, Hashable, Identifiable {
        public let text: String
        public let range: Range<Int>
        public let kind: String
        public var id: Int { range.lowerBound }
        /// The start of the token that became the tree node; `nil` for parentheses, which don't become nodes.
        public let node: Int?
    }

    public static let tokens: [Token] = {
        let chars = Array(source)
        var tokens: [Token] = []
        var at = 0
        while at < chars.count {
            if chars[at] == " " { at += 1; continue }
            var end = at + 1
            if chars[at].isLetter { while end < chars.count, chars[end].isLetter { end += 1 } }
            let text = String(chars[at..<end])
            let kind = text.first!.isLetter ? "id" : text.first!.isNumber ? "num" : "()".contains(text) ? "punct" : "op"
            tokens.append(Token(text: text, range: at..<end, kind: kind, node: kind == "punct" ? nil : at))
            at = end
        }
        return tokens
    }()

    /// The token that covers a character; `nil` on a space.
    public static func token(at index: Int) -> Token? { tokens.first { $0.range.contains(index) } }

    /// The AST; each node's id is the start of the token it came from.
    public static func tree(typed: Bool) -> GuideTree {
        func node(_ at: Int, _ children: [GuideTree] = []) -> GuideTree {
            let token = tokens.first { $0.id == at }!
            return GuideTree(id: at, label: token.text, kind: token.kind, tag: typed ? "int" : nil, children: children)
        }
        return node(6, [node(0), node(10, [node(8), node(15, [node(13), node(17)])])])
    }

    public struct Instruction: Sendable, Hashable {
        public let text: String
        /// The node the instruction came from.
        public let node: Int
    }

    /// Code for a stack machine: operands first, then the operation.
    public static let instructions: [Instruction] = {
        let names = ["+": "add", "*": "mul"]
        func emit(_ tree: GuideTree) -> [Instruction] {
            if tree.label == "=" { return emit(tree.children[1]) + [Instruction(text: "store \(tree.children[0].label)", node: tree.id)] }
            guard !tree.children.isEmpty else { return [Instruction(text: "push \(tree.label)", node: tree.id)] }
            return tree.children.flatMap(emit) + [Instruction(text: names[tree.label]!, node: tree.id)]
        }
        return emit(tree(typed: false))
    }()
}

/// From CST to AST in stages: first the punctuation goes, then the single-child nodes, and finally
/// the operator moves up into the rule's place.
public struct TreeCollapse: Sendable {
    public enum Stage: Sendable, Hashable {
        case concrete, punctuation
        /// The single-child nodes of a rule (`factor`, `term` or `expr`).
        case chain(String)
        case operators
    }

    public struct Step: Sendable {
        public let stage: Stage
        public let tree: GuideTree
    }

    public let steps: [Step]
    /// The CST nodes that became each AST node.
    public let origins: [Int: Set<Int>]

    public init(_ concrete: GuideTree) {
        var origins: [Int: Set<Int>] = [:]
        func record(_ tree: GuideTree) { origins[tree.id] = [tree.id]; tree.children.forEach(record) }
        record(concrete)

        func copy(_ tree: GuideTree, _ children: [GuideTree], id: Int? = nil, label: String? = nil, kind: String? = nil) -> GuideTree {
            GuideTree(id: id ?? tree.id, label: label ?? tree.label, kind: kind ?? tree.kind, children: children)
        }
        func withoutPunctuation(_ tree: GuideTree) -> GuideTree {
            for gone in tree.children where gone.kind == "punct" { origins[tree.id]!.insert(gone.id) }
            return copy(tree, tree.children.filter { $0.kind != "punct" }.map(withoutPunctuation))
        }
        func collapsing(_ rule: String, _ tree: GuideTree) -> GuideTree {
            let children = tree.children.map { collapsing(rule, $0) }
            guard tree.label == rule, tree.kind == "nt", children.count == 1 else { return copy(tree, children) }
            origins[children[0].id]!.formUnion(origins[tree.id]!)
            return children[0]
        }
        func lifting(_ tree: GuideTree) -> GuideTree {
            let children = tree.children.map(lifting)
            guard tree.kind == "nt", children.count >= 3 else { return copy(tree, children) }
            // `a + b + c` in a single list: each operator wraps what has already been built on the left.
            var left = children[0]
            for i in stride(from: 1, to: children.count - 1, by: 2) {
                left = copy(children[i], [left, children[i + 1]])
            }
            origins[left.id]!.formUnion(origins[tree.id]!)
            return left
        }

        var steps = [Step(stage: .concrete, tree: concrete)]
        func add(_ stage: Stage, _ tree: GuideTree) {
            if tree != steps.last!.tree { steps.append(Step(stage: stage, tree: tree)) }
        }
        add(.punctuation, withoutPunctuation(concrete))
        for rule in ["factor", "term", "expr"] { add(.chain(rule), collapsing(rule, steps.last!.tree)) }
        add(.operators, lifting(steps.last!.tree))
        self.steps = steps
        self.origins = origins
    }
}
