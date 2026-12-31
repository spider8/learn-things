import LearnCore

/// Roslyn's two trees in miniature, for `a + a`. The green one stores widths and is shared: two
/// equal `a` are the same object. The red one is born while going down the green one and knows the
/// position and the parent.
public final class GreenNode: Sendable {
    public enum Kind: Sendable, Hashable { case file, sum, name, op, space }

    public let kind: Kind
    /// A leaf's text; empty in inner nodes.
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
    /// The parent's id; nil at the root.
    public let parent: Int?
}

public enum RedGreen {
    /// The green tree of `a + a`, always the same. Equal leaves are created only once.
    public static let sum: GreenNode = {
        let name = GreenNode(.name, text: "a")
        let space = GreenNode(.space, text: " ")
        return GreenNode(.sum, children: [name, space, GreenNode(.op, text: "+"), space, name])
    }()

    /// The file with a few spaces before the sum: a new node that points to the same sum.
    public static func file(leadingSpaces: Int) -> GreenNode {
        guard leadingSpaces > 0 else { return GreenNode(.file, children: [sum]) }
        return GreenNode(.file, children: [GreenNode(.space, text: String(repeating: " ", count: leadingSpaces)), sum])
    }

    /// Goes down the green tree adding up widths: that is where positions come from.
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
