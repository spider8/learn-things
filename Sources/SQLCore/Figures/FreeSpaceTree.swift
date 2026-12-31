/// The max tree of one free space map page, with only the branch of the first 16 heap pages. Each
/// leaf stores the free space in units of 32 bytes.
public struct FreeSpaceTree: Sendable, Equatable {
    public static let unit = 32
    public static let leaves = 16

    /// In levels: position 0 is the top, and the children of `i` are `2i + 1` and `2i + 2`.
    public private(set) var nodes: [Int]
    /// How many pages the table has; the leaves after them are zero.
    public let pages: Int

    public init(_ categories: [Int]) {
        pages = categories.count
        nodes = Array(repeating: 0, count: Self.leaves * 2 - 1)
        for (page, value) in categories.enumerated() { set(page, to: value) }
    }

    /// `vis_demo` after deleting one row in three and running `VACUUM`.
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

    /// The nodes the search goes through, from the top to the leaf; only the top when no page fits.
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
