import LearnCore

/// As duas árvores do Roslyn em miniatura, para `a + a`. A verde guarda larguras e é
/// compartilhada: dois `a` iguais são o mesmo objeto. A vermelha nasce ao descer pela verde e
/// sabe a posição e o pai.
public final class GreenNode: Sendable {
    public enum Kind: Sendable, Hashable { case file, sum, name, op, space }

    public let kind: Kind
    /// O texto de uma folha; vazio nos nós de dentro.
    public let text: String
    public let children: [GreenNode]
    public let width: Int

    init(_ kind: Kind, text: String = "", children: [GreenNode] = []) {
        self.kind = kind
        self.text = text
        self.children = children
        width = children.isEmpty ? text.count : children.reduce(0) { $0 + $1.width }
    }
}

public struct RedNode: Sendable, Identifiable {
    public let id: Int
    public let green: GreenNode
    public let start: Int
    /// O id do pai; nil na raiz.
    public let parent: Int?
}

public enum RedGreen {
    /// A árvore verde de `a + a`, sempre a mesma. As folhas iguais são criadas uma vez só.
    public static let sum: GreenNode = {
        let name = GreenNode(.name, text: "a")
        let space = GreenNode(.space, text: " ")
        return GreenNode(.sum, children: [name, space, GreenNode(.op, text: "+"), space, name])
    }()

    /// O arquivo com alguns espaços antes da soma: um nó novo que aponta para a mesma soma.
    public static func file(leadingSpaces: Int) -> GreenNode {
        guard leadingSpaces > 0 else { return GreenNode(.file, children: [sum]) }
        return GreenNode(.file, children: [GreenNode(.space, text: String(repeating: " ", count: leadingSpaces)), sum])
    }

    /// Desce pela verde somando larguras: é daqui que saem as posições.
    public static func red(_ root: GreenNode) -> [RedNode] {
        var nodes: [RedNode] = []
        func visit(_ green: GreenNode, at start: Int, parent: Int?) {
            let id = nodes.count
            nodes.append(RedNode(id: id, green: green, start: start, parent: parent))
            var offset = start
            for child in green.children {
                visit(child, at: offset, parent: id)
                offset += child.width
            }
        }
        visit(root, at: 0, parent: nil)
        return nodes
    }
}
