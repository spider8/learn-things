/// As primeiras linhas de `sales`, do capítulo 23, guardadas por linha e por coluna.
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
        /// Veio junto, na mesma página ou no mesmo bloco.
        case wasted
        /// O lugar da linha que ainda não foi gravada.
        case free
    }

    /// `sales` em ordem de `id`; a nona linha é a que a gravação acrescenta.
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

    /// Se a página de linhas (`0` ou `1`) é tocada.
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

    // MARK: A tabela inteira, medida

    /// Páginas que o servidor lê nas 60 mil linhas de `sales`. Por coluna, cada uma virou blocos de 10 mil
    /// valores num array, que o TOAST comprime.
    package static let heapPages = 442
    package static let indexAndHeap = 3
    package static let columnPages: [Column: (all: Int, oneRow: Int)] = [.id: (43, 8), .uf: (19, 4), .metodo: (1, 1), .criado: (49, 9), .valor: (37, 7)]

    /// Nulo na gravação, que não foi medida.
    package func pages(byColumn: Bool) -> Int? {
        switch task {
        case .sum: byColumn ? columns.reduce(0) { $0 + Self.columnPages[$1]!.all } : Self.heapPages
        case .readRow: byColumn ? Column.allCases.reduce(0) { $0 + Self.columnPages[$1]!.oneRow } : Self.indexAndHeap
        case .writeRow: nil
        }
    }
}
