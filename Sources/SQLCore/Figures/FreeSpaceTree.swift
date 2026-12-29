/// A árvore de máximos de uma página do free space map, só com o ramo das primeiras 16 páginas do heap.
/// Cada folha guarda o espaço livre em unidades de 32 bytes.
public struct FreeSpaceTree: Sendable, Equatable {
    public static let unit = 32
    public static let leaves = 16

    /// Em níveis: a posição 0 é o topo, e os filhos de `i` são `2i + 1` e `2i + 2`.
    public private(set) var nodes: [Int]
    /// Quantas páginas a tabela tem; as folhas depois delas valem zero.
    public let pages: Int

    public init(_ categories: [Int]) {
        pages = categories.count
        nodes = Array(repeating: 0, count: Self.leaves * 2 - 1)
        for (page, value) in categories.enumerated() { set(page, to: value) }
    }

    /// `vis_demo` depois de apagar uma linha em cada três e rodar `VACUUM`.
    public static let demo = FreeSpaceTree(Array(repeating: 83, count: 12) + [194])

    public static func node(ofPage page: Int) -> Int { leaves - 1 + page }
    public static func category(bytes: Int) -> Int { (bytes + unit - 1) / unit }

    public mutating func set(_ page: Int, to value: Int) {
        var node = Self.node(ofPage: page)
        nodes[node] = value
        while node > 0 {
            node = (node - 1) / 2
            nodes[node] = max(nodes[2 * node + 1], nodes[2 * node + 2])
        }
    }

    /// Os nós por onde a busca passa, do topo à folha; só o topo quando nenhuma página serve.
    public func path(for category: Int) -> [Int] {
        var node = 0, path = [0]
        guard nodes[0] >= category else { return path }
        while node < Self.leaves - 1 {
            node = 2 * node + (nodes[2 * node + 1] >= category ? 1 : 2)
            path.append(node)
        }
        return path
    }

    public func page(for category: Int) -> Int? {
        let last = path(for: category).last!
        return last >= Self.leaves - 1 ? last - (Self.leaves - 1) : nil
    }
}
