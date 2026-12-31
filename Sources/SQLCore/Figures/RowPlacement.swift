/// The same five-row table in a heap with two indexes (PostgreSQL) and inside the key's B+tree
/// (InnoDB). The PostgreSQL side is checked in the server; the InnoDB one follows the MySQL 8.4
/// manual ("Clustered and Secondary Indexes").
package struct RowPlacement: Sendable {
    package enum Engine: CaseIterable, Sendable { case heap, clustered }
    package enum Task: CaseIterable, Sendable { case key, email, range, update }
    package enum Place: Hashable, Sendable { case email, key, heap }

    package struct Row: Hashable, Sendable { package let id: Int, name: String }
    /// The address in the heap: page and position.
    package struct Slot: Hashable, Sendable, CustomStringConvertible {
        package let page: Int, item: Int
        package init(page: Int, item: Int) { self.page = page; self.item = item }
        package var description: String { "(\(page),\(item))" }
    }

    /// A stop: the structure, and what is read or written in it, in order.
    package struct Hop: Hashable, Sendable {
        package let place: Place, ids: [Int]
        /// A lookup goes down the tree; one that continues reading in the leaf doesn't go down again.
        package var descents = 0
        package var writes = false
    }

    /// In the order they arrived; three fit per page.
    package static let rows = [Row(id: 3, name: "ana"), .init(id: 1, name: "bia"), .init(id: 5, name: "caio"), .init(id: 2, name: "davi"), .init(id: 4, name: "eva")]
    package static let perPage = 3, asked = 1, range = 1...3

    package static func slot(of id: Int) -> Slot {
        let i = rows.firstIndex { $0.id == id }!
        return Slot(page: i / perPage, item: i % perPage + 1)
    }
    /// Where the requested row goes when it changes: its page is full.
    package static let moved = Slot(page: 1, item: 3)

    package let engine: Engine, task: Task
    package let hops: [Hop]

    package init(_ engine: Engine, _ task: Task) {
        self.engine = engine
        self.task = task
        let one = [Self.asked], many = Array(Self.range)
        hops = switch (engine, task) {
        case (.heap, .key): [Hop(place: .key, ids: one, descents: 1), Hop(place: .heap, ids: one)]
        case (.heap, .email): [Hop(place: .email, ids: one, descents: 1), Hop(place: .heap, ids: one)]
        case (.heap, .range): [Hop(place: .key, ids: many, descents: 1)] + many.map { Hop(place: .heap, ids: [$0]) }
        case (.heap, .update): [Hop(place: .heap, ids: one, writes: true), Hop(place: .key, ids: one, descents: 1, writes: true), Hop(place: .email, ids: one, descents: 1, writes: true)]
        case (.clustered, .key): [Hop(place: .key, ids: one, descents: 1)]
        case (.clustered, .email): [Hop(place: .email, ids: one, descents: 1), Hop(place: .key, ids: one, descents: 1)]
        case (.clustered, .range): [Hop(place: .key, ids: many, descents: 1)]
        case (.clustered, .update): [Hop(place: .key, ids: one, writes: true)]
        }
    }

    package func descents(through step: Int) -> Int { hops.prefix(step + 1).reduce(0) { $0 + $1.descents } }
    /// Trips to the heap, counting each return to the same page.
    package func visits(through step: Int) -> Int { hops.prefix(step + 1).count { $0.place == .heap } }
    package func newEntries(through step: Int) -> Int { engine == .clustered ? 0 : hops.prefix(step + 1).count { $0.writes && $0.place != .heap } }
    package func moved(at step: Int) -> Bool { engine == .heap && task == .update && step >= 0 }
}
