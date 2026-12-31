import LearnCore
/// A handwritten tree, without ids, for diagrams that show fixed trees.
public struct TreeSketch: Sendable {
    public var label: String
    public var kind: String
    public var tag: String?
    public var cls: String?
    public var children: [TreeSketch]

    public init(_ label: String, kind: String, tag: String? = nil, cls: String? = nil, _ children: [TreeSketch] = []) {
        self.label = label
        self.kind = kind
        self.tag = tag
        self.cls = cls
        self.children = children
    }

    /// The same tree with unique ids in preorder, which `TreeLayout` uses as a key.
    public var numbered: GuideTree {
        var next = 0
        return number(&next)
    }

    private func number(_ next: inout Int) -> GuideTree {
        let id = next
        next += 1
        let kids = children.map { $0.number(&next) }
        return GuideTree(id: id, label: label, kind: kind, tag: tag, cls: cls, children: kids)
    }
}

/// In `demos.json`, `tag`, `cls` and `children` only appear when they exist.
extension TreeSketch: Decodable {
    private enum CodingKeys: String, CodingKey { case label, kind, tag, cls, children }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            try c.decode(String.self, forKey: .label),
            kind: try c.decode(String.self, forKey: .kind),
            tag: try c.decodeIfPresent(String.self, forKey: .tag),
            cls: try c.decodeIfPresent(String.self, forKey: .cls),
            try c.decodeIfPresent([TreeSketch].self, forKey: .children) ?? []
        )
    }
}
