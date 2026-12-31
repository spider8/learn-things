/// The 15 categories of the course stored in four ways, and what each operation reads and writes in
/// each one (chapter 12). `ModelingFigureTests` runs the same operations in the server.
public struct TreeStore: Sendable {
    public enum Shape: String, CaseIterable, Sendable { case adjacency, path, nested, closure }
    public enum Operation: String, CaseIterable, Sendable { case subtree, ancestors, insert, move }

    /// A stored value: in the category's row, or a pair of the closure table.
    public enum Cell: Hashable, Sendable {
        case node(Int)
        case pair(ancestor: Int, Int)
    }

    /// A category with everything the four ways store about it.
    public struct Row: Identifiable, Equatable, Sendable {
        public let id: Int
        public let name: String
        public let parent: Int?
        public let depth: Int
        public let path: String
        public let left, right: Int
        /// From the root to itself.
        public let ancestors: [Int]
    }

    public struct Stage: Sendable {
        public let rows: [Row]
        public var read: Set<Cell> = []
        /// Read for nothing.
        public var discarded: Set<Cell> = []
        public var written: Set<Cell> = []
        public var erased: Set<Cell> = []
        /// The part of the `lft` scale that the query asks for.
        public var band: ClosedRange<Int>?
        public var sql = ""
    }

    public let shape: Shape
    public let operation: Operation
    /// The first step is the stored tree, before anything.
    public let stages: [Stage]

    /// How many index lookups (for reads) or rows written (for writes). The second number, in the
    /// closure table, is that of the `categories` table, where the names are.
    public var cost: (main: Int, names: Int) {
        switch (operation, shape) {
        case (.subtree, .adjacency): (7, 0)
        case (.subtree, .closure): (1, 6)
        case (.ancestors, .adjacency): (3, 0)
        case (.ancestors, .closure): (1, 3)
        case (.subtree, .nested), (.ancestors, .nested): (2, 0)
        case (.subtree, .path), (.ancestors, .path), (.insert, .adjacency), (.insert, .path), (.move, .adjacency): (1, 0)
        case (.insert, .nested): (14, 0)
        case (.insert, .closure): (3, 1)
        case (.move, .path): (3, 0)
        case (.move, .nested): (10, 0)
        case (.move, .closure): (6, 0)
        }
    }

    private static let names = [1: "Eletrônicos", 2: "Computadores", 3: "Notebooks", 4: "Periféricos", 5: "Celulares", 6: "Áudio", 7: "Casa", 8: "Cozinha", 9: "Móveis", 10: "Escritório",
                                11: "Livros", 12: "Tecnologia", 13: "Ficção", 14: "Esportes", 15: "Ciclismo", 16: "Tablets"]
    private static let children = [0: [1, 7, 11, 14], 1: [2, 5, 6], 2: [3, 4], 7: [8, 9], 9: [10], 11: [12, 13], 14: [15]]

    public static let stored = walk(children)
    public static let inserted = walk(children.merging([2: [3, 4, 16]]) { $1 })
    public static let moved = walk(children.merging([1: [5, 6], 7: [8, 9, 2]]) { $1 })

    private static func walk(_ children: [Int: [Int]]) -> [Row] {
        var rows: [Row] = [], counter = 0
        func visit(_ id: Int, parent: Int?, above: [Int]) {
            counter += 1
            let left = counter, place = rows.count, line = above + [id]
            rows.append(Row(id: id, name: names[id]!, parent: parent, depth: above.count, path: "", left: 0, right: 0, ancestors: line))
            for child in children[id] ?? [] { visit(child, parent: id, above: line) }
            counter += 1
            rows[place] = Row(id: id, name: names[id]!, parent: parent, depth: above.count, path: line.map(String.init).joined(separator: "."), left: left, right: counter, ancestors: line)
        }
        for root in children[0]! { visit(root, parent: nil, above: []) }
        return rows
    }

    public init(_ shape: Shape, _ operation: Operation) {
        self.shape = shape
        self.operation = operation
        let before = Self.stored
        func nodes(_ ids: [Int]) -> Set<Cell> { Set(ids.map(Cell.node)) }
        func pairs(_ rows: [Row], _ fits: (_ ancestor: Int, _ node: Int) -> Bool) -> Set<Cell> {
            Set(rows.flatMap { row in row.ancestors.filter { fits($0, row.id) }.map { Cell.pair(ancestor: $0, row.id) } })
        }
        /// The rows whose numbering changed from one tree to the other.
        func renumbered(_ after: [Row]) -> [Int] {
            after.filter { row in before.first { $0.id == row.id }.map { ($0.left, $0.right) != (row.left, row.right) } ?? false }.map(\.id)
        }
        let below = [1, 2, 3, 4, 5, 6], above = [7, 9, 10]

        let work: [Stage] = switch (operation, shape) {
        case (.subtree, .adjacency): [
            Stage(rows: before, read: nodes([1]), sql: "WHERE id = 1"),
            Stage(rows: before, read: nodes([1, 2, 5, 6]), sql: "WHERE parent_id = 1"),
            Stage(rows: before, read: nodes(below), sql: "WHERE parent_id IN (2, 5, 6)"),
            Stage(rows: before, read: nodes(below), sql: "WHERE parent_id IN (3, 4)"),
        ]
        case (.subtree, .path): [Stage(rows: before, read: nodes(below), sql: "WHERE path <@ '1'")]
        case (.subtree, .nested): [
            Stage(rows: before, read: nodes([1]), sql: "WHERE id = 1"),
            Stage(rows: before, read: nodes(below), band: 1...12, sql: "WHERE lft BETWEEN 1 AND 12"),
        ]
        case (.subtree, .closure): [
            Stage(rows: before, read: pairs(before) { ancestor, _ in ancestor == 1 }, sql: "WHERE ancestor_id = 1"),
            Stage(rows: before, read: pairs(before) { ancestor, _ in ancestor == 1 }.union(nodes(below)), sql: "JOIN categories c\n  ON c.id = descendant_id"),
        ]
        case (.ancestors, .adjacency): [
            Stage(rows: before, read: nodes([10]), sql: "WHERE id = 10"),
            Stage(rows: before, read: nodes([10, 9]), sql: "WHERE id = 9"),
            Stage(rows: before, read: nodes(above), sql: "WHERE id = 7"),
        ]
        case (.ancestors, .path): [Stage(rows: before, read: nodes(above), sql: "WHERE path @> '7.9.10'")]
        case (.ancestors, .nested): [
            Stage(rows: before, read: nodes([10]), sql: "WHERE id = 10"),
            Stage(rows: before, read: nodes(above), discarded: nodes(before.filter { $0.right >= 17 && $0.left > 17 }.map(\.id)), band: 17...17, sql: "WHERE 17 BETWEEN lft AND rgt"),
        ]
        case (.ancestors, .closure): [
            Stage(rows: before, read: pairs(before) { $1 == 10 }, sql: "WHERE descendant_id = 10"),
            Stage(rows: before, read: pairs(before) { $1 == 10 }.union(nodes(above)), sql: "JOIN categories c\n  ON c.id = ancestor_id"),
        ]
        case (.insert, .adjacency): [Stage(rows: Self.inserted, written: nodes([16]), sql: "INSERT INTO categories\nVALUES (16, 'Tablets', 2)")]
        case (.insert, .path): [
            Stage(rows: before, read: nodes([2]), sql: "SELECT path FROM cat_path\nWHERE id = 2"),
            Stage(rows: Self.inserted, written: nodes([16]), sql: "INSERT INTO cat_path\nVALUES (16, 'Tablets', '1.2.16')"),
        ]
        case (.insert, .nested): [
            Stage(rows: Self.inserted.filter { $0.id != 16 }, written: nodes(renumbered(Self.inserted)), sql: "UPDATE cat_nested SET rgt = rgt + 2, …\nWHERE rgt >= 7"),
            Stage(rows: Self.inserted, written: nodes(renumbered(Self.inserted) + [16]), sql: "INSERT INTO cat_nested\nVALUES (16, 'Tablets', 7, 8)"),
        ]
        case (.insert, .closure): [
            Stage(rows: before, read: pairs(before) { $1 == 2 }, sql: "SELECT ancestor_id FROM cat_closure\nWHERE descendant_id = 2"),
            Stage(rows: Self.inserted, written: pairs(Self.inserted) { $1 == 16 }.union(nodes([16])), sql: "INSERT INTO cat_closure\nVALUES (1, 16, 2), (2, 16, 1), (16, 16, 0)"),
        ]
        case (.move, .adjacency): [Stage(rows: Self.moved, written: nodes([2]), sql: "UPDATE categories SET parent_id = 7\nWHERE id = 2")]
        case (.move, .path): [Stage(rows: Self.moved, written: nodes([2, 3, 4]), sql: "UPDATE cat_path SET path = …\nWHERE path <@ '1.2'")]
        case (.move, .nested): [Stage(rows: Self.moved, written: nodes(renumbered(Self.moved)), sql: "UPDATE cat_nested SET lft = …, rgt = …\nWHERE rgt >= 2 AND lft < 20")]
        case (.move, .closure): [
            Stage(rows: before, erased: pairs(before) { $0 == 1 && [2, 3, 4].contains($1) }, sql: "DELETE FROM cat_closure …"),
            Stage(rows: Self.moved, written: pairs(Self.moved) { $0 == 7 && [2, 3, 4].contains($1) }, sql: "INSERT INTO cat_closure …"),
        ]
        }
        stages = [Stage(rows: before)] + work
    }
}
