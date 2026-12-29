import Foundation
import LearnCore

/// `total = 2 * (3 + 4)` nas cinco formas por que passa num compilador, com o fio que liga cada pedaço ao
/// mesmo pedaço nas outras.
public enum SourceStages {
    public static let source = "total = 2 * (3 + 4)"

    public struct Token: Sendable, Hashable, Identifiable {
        public let text: String
        public let range: Range<Int>
        public let kind: String
        public var id: Int { range.lowerBound }
        /// O começo do token que virou o nó da árvore; `nil` para os parênteses, que não viram nó.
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

    /// O token que cobre um caractere; `nil` num espaço.
    public static func token(at index: Int) -> Token? { tokens.first { $0.range.contains(index) } }

    /// A AST; o id de cada nó é o começo do token de que ele veio.
    public static func tree(typed: Bool) -> GuideTree {
        func node(_ at: Int, _ children: [GuideTree] = []) -> GuideTree {
            let token = tokens.first { $0.id == at }!
            return GuideTree(id: at, label: token.text, kind: token.kind, tag: typed ? "int" : nil, children: children)
        }
        return node(6, [node(0), node(10, [node(8), node(15, [node(13), node(17)])])])
    }

    public struct Instruction: Sendable, Hashable {
        public let text: String
        /// O nó de que a instrução saiu.
        public let node: Int
    }

    /// Código para uma máquina de pilha: os operandos primeiro, a operação depois.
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

/// Da CST à AST em etapas: primeiro sai a pontuação, depois os nós de um filho só, e por fim o operador
/// sobe para o lugar da regra.
public struct TreeCollapse: Sendable {
    public enum Stage: Sendable, Hashable {
        case concrete, punctuation
        /// Os nós de um filho só de uma regra (`factor`, `term` ou `expr`).
        case chain(String)
        case operators
    }

    public struct Step: Sendable {
        public let stage: Stage
        public let tree: GuideTree
    }

    public let steps: [Step]
    /// Os nós da CST que viraram cada nó da AST.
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
            // `a + b + c` numa lista só: cada operador abraça o que já foi montado à esquerda.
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
