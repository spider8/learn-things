import LearnCore
/// Uma árvore escrita à mão, sem ids, para os diagramas que mostram árvores fixas.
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

    /// A mesma árvore com ids únicos em pré-ordem, que o `TreeLayout` usa como chave.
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

/// Em `demos.json`, `tag`, `cls` e `children` só aparecem quando existem.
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
