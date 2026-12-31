/// The first rows of `sales`, from chapter 23, stored by row and by column.
package struct RowColumnPages: Hashable, Sendable {
    package enum Column: Int, CaseIterable, Sendable {
        case id, uf, metodo, criado, valor
        package var name: String { ["id", "state", "method", "created_at", "value"][rawValue] }
    }

    package enum Task: CaseIterable, Sendable { case sum, readRow, writeRow }

    package struct Cell: Hashable, Sendable {
        package let row: Int
        package let column: Column
        package init(row: Int, column: Column) { (self.row, self.column) = (row, column) }
    }

    package enum State: Sendable {
        case untouched
        case used
        /// It came along, on the same page or in the same block.
        case wasted
        /// The place of the row that hasn't been written yet.
        case free
    }

    /// `sales` in `id` order; the ninth row is the one the write adds.
    package static let rows = [
        ["1", "PE", "cartao", "00:00:13", "236.22"], ["2", "PE", "boleto", "00:00:26", "347.26"], ["3", "SC", "pix", "00:00:39", "390.79"],
        ["4", "PR", "cartao", "00:00:52", "63.15"], ["5", "RS", "boleto", "00:01:05", "189.40"], ["6", "SP", "pix", "00:01:18", "310.88"],
        ["7", "SC", "cartao", "00:01:31", "401.75"], ["8", "RS", "boleto", "00:01:44", "335.24"], ["9", "PE", "pix", "00:01:57", "283.34"],
    ]
    package static let rowsPerPage = 5
    package static let target = 5

    package var task: Task
    package var columns: Set<Column>

    package init(task: Task, columns: Set<Column>) { (self.task, self.columns) = (task, columns) }

    private var needed: Set<Column> { task == .sum ? columns : Set(Column.allCases) }

    /// Whether the row page (`0` or `1`) is touched.
    package func touches(page: Int) -> Bool {
        switch task {
        case .sum: true
        case .readRow: page == (Self.target - 1) / Self.rowsPerPage
        case .writeRow: page == (Self.rows.count - 1) / Self.rowsPerPage
        }
    }

    package func touches(column: Column) -> Bool { needed.contains(column) }

    package func state(_ cell: Cell, byColumn: Bool) -> State {
        let new = cell.row > Self.rows.count - 1
        if new, task != .writeRow { return .free }
        guard byColumn ? touches(column: cell.column) : touches(page: (cell.row - 1) / Self.rowsPerPage) else { return .untouched }
        return switch task {
        case .sum: needed.contains(cell.column) ? .used : .wasted
        case .readRow: cell.row == Self.target ? .used : .wasted
        case .writeRow: new ? .used : .wasted
        }
    }

    // MARK: The whole table, measured

    /// Pages the server reads for the 60 thousand rows of `sales`. By column, each one became
    /// blocks of 10 thousand values in an array, which TOAST compresses.
    package static let heapPages = 442
    package static let indexAndHeap = 3
    package static let columnPages: [Column: (all: Int, oneRow: Int)] = [.id: (43, 8), .uf: (19, 4), .metodo: (1, 1), .criado: (49, 9), .valor: (37, 7)]

    /// Nil for the write, which wasn't measured.
    package func pages(byColumn: Bool) -> Int? {
        switch task {
        case .sum: byColumn ? columns.reduce(0) { $0 + Self.columnPages[$1]!.all } : Self.heapPages
        case .readRow: byColumn ? Column.allCases.reduce(0) { $0 + Self.columnPages[$1]!.oneRow } : Self.indexAndHeap
        case .writeRow: nil
        }
    }
}
