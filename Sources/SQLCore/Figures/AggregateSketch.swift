/// An aggregate as a state box: it starts in the initial state, changes on each row and, at the
/// end, becomes the result.
package struct AggregateSketch: Sendable {
    package enum Function: String, CaseIterable, Sendable {
        case countAll = "count(*)", count = "count(x)", sum = "sum(x)", avg = "avg(x)", max = "max(x)", arrayAgg = "array_agg(x)"
    }
    package enum Input: String, CaseIterable, Sendable { case all, none, filtered }
    /// What a row does to a box.
    package enum Effect: Sendable { case changed, skipped, called }

    package static let values: [Int?] = [5, nil, 3, 4]

    package let input: Input

    package init(_ input: Input) { self.input = input }

    /// The rows that reach the door: with `none`, none.
    package var rows: [Int?] { input == .none ? [] : Self.values }
    /// The `FILTER (WHERE x > 3)`, before the boxes.
    package func enters(_ value: Int?) -> Bool { input != .filtered || (value ?? 0) > 3 }

    package func effect(_ function: Function, _ value: Int?) -> Effect {
        guard value == nil else { return .changed }
        // The `sum` transition is not STRICT: it is called with the NULL and adds nothing.
        return function == .countAll || function == .arrayAgg ? .changed : function == .sum ? .called : .skipped
    }

    private func seen(_ count: Int) -> [Int?] { rows.prefix(count).filter(enters) }

    /// The state after the first `count` rows, as PostgreSQL stores it.
    package func state(_ function: Function, after count: Int) -> String {
        let seen = seen(count), known = seen.compactMap(\.self)
        switch function {
        case .countAll: return "\(seen.count)"
        case .count: return "\(known.count)"
        case .sum: return known.isEmpty ? "NULL" : "\(known.reduce(0, +))"
        case .avg: return "{\(known.count), \(known.reduce(0, +))}"
        case .max: return known.max().map(String.init) ?? "NULL"
        case .arrayAgg: return seen.isEmpty ? "NULL" : "{" + seen.map { $0.map(String.init) ?? "NULL" }.joined(separator: ", ") + "}"
        }
    }

    /// The result: only `avg` has a calculation to do at the end.
    package func result(_ function: Function) -> String {
        guard function == .avg else { return state(function, after: rows.count) }
        let known = seen(rows.count).compactMap(\.self)
        guard !known.isEmpty else { return "NULL" }
        let hundredths = known.reduce(0, +) * 100 / known.count
        return "\(hundredths / 100).\(String(hundredths % 100 + 100).suffix(2))"
    }

    package func sql(_ function: Function) -> String {
        function.rawValue + (input == .filtered ? " FILTER (WHERE x > 3)" : "")
    }
}

/// Three months by three methods, with the margins each way of grouping computes.
package struct RollupSketch: Sendable {
    package enum Form: String, CaseIterable, Sendable {
        case plain = "month, method", rollup = "ROLLUP (month, method)", reversed = "ROLLUP (method, month)", cube = "CUBE (month, method)", sets = "GROUPING SETS ((month), (method))"
    }
    /// A grouping set. The number is what `GROUPING(month, method)` returns for it.
    package enum Level: Int, CaseIterable, Sendable { case cell = 0, month, method, total }

    package static let months = ["2025-10-01", "2025-11-01", "2025-12-01"]
    package static let methods = ["boleto", "cartao", "pix"]
    /// In cents, one row per month.
    package static let receipts = [[3_996_626, 3_113_078, 2_846_570], [2_122_867, 3_389_424, 4_017_148], [496_516, 658_357, 267_384]]

    package let form: Form

    package init(_ form: Form) { self.form = form }

    package var levels: [Level] {
        switch form {
        case .plain: [.cell]
        case .rollup: [.cell, .month, .total]
        case .reversed: [.cell, .method, .total]
        case .cube: Level.allCases
        case .sets: [.month, .method]
        }
    }

    package static func rows(_ level: Level) -> Int { level == .cell ? 9 : level == .total ? 1 : 3 }
    package var rows: Int { levels.reduce(0) { $0 + Self.rows($1) } }

    /// Without the month, or without the method, the sum is that of the margin.
    package static func amount(month: Int?, method: Int?) -> Int {
        let rows = month.map { [receipts[$0]] } ?? receipts
        return rows.flatMap { row in method.map { [row[$0]] } ?? row }.reduce(0, +)
    }
    package static func level(month: Int?, method: Int?) -> Level { month == nil ? (method == nil ? .total : .method) : method == nil ? .month : .cell }
}

/// The position of a percentile among sorted values.
package struct PercentileSketch: Sendable {
    package static let salaries = [4_800, 4_800, 5_100, 8_700, 8_900, 19_500, 21_000, 33_000]
    package static var mean: Double { Double(salaries.reduce(0, +)) / Double(salaries.count) }

    /// In hundredths, so the calculation doesn't depend on the rounding of a `Double`.
    package let hundredths: Int

    package init(hundredths: Int) { self.hundredths = hundredths }

    /// Between 0 and 7: the fraction of the way between the first and last value.
    package var position: Double { Double(hundredths * (Self.salaries.count - 1)) / 100 }
    package var continuous: Double {
        let low = Int(position), high = min(low + 1, Self.salaries.count - 1)
        return Double(Self.salaries[low]) + (position - Double(low)) * Double(Self.salaries[high] - Self.salaries[low])
    }
    /// The first one whose cumulative position reaches the fraction.
    package var discreteIndex: Int { Self.salaries.indices.first { ($0 + 1) * 100 >= hundredths * Self.salaries.count } ?? 0 }
    package var discrete: Int { Self.salaries[discreteIndex] }
}

/// The same `GROUP BY` with a hash table and with sorted input.
package struct GroupingSketch: Sendable {
    package struct Row: Identifiable, Sendable {
        package let id: Int
        package let key: String
        package let value: Int
    }
    package struct Box: Identifiable, Hashable, Sendable {
        package let key: String
        package var sum: Int
        package var id: String { key }
    }
    /// How everything stands after each step.
    package struct Moment: Sendable {
        package var row: Row?
        package var boxes: [Box] = []
        package var output: [Box] = []
        /// The rows waiting on disk.
        package var waiting: [Row] = []
        /// The current row opened a box, added to an existing one, or went to disk.
        package enum Act: Sendable { case opened, added, spilled, flushed, start, secondPass }
        package var act = Act.start
        package var secondPass = false
    }

    package static let file = [("pix", 3), ("cartao", 5), ("pix", 2), ("boleto", 4), ("cartao", 1), ("boleto", 6), ("pix", 1), ("cartao", 2)]
        .enumerated().map { Row(id: $0.offset, key: $0.element.0, value: $0.element.1) }

    package let sorted: Bool
    /// How many boxes fit in the hash's memory.
    package let limit: Int

    package init(sorted: Bool, limit: Int = 3) {
        self.sorted = sorted
        self.limit = limit
    }

    package var input: [Row] { sorted ? Self.file.sorted { ($0.key, $0.id) < ($1.key, $1.id) } : Self.file }

    package var moments: [Moment] {
        var now = Moment(), all: [Moment] = []
        func feed(_ row: Row) {
            now.row = row
            if let i = now.boxes.firstIndex(where: { $0.key == row.key }) {
                now.boxes[i].sum += row.value
                now.act = .added
            } else if sorted {
                now.output += now.boxes
                now.boxes = [Box(key: row.key, sum: row.value)]
                now.act = .opened
            } else if now.boxes.count < limit {
                now.boxes.append(Box(key: row.key, sum: row.value))
                now.act = .opened
            } else {
                now.waiting.append(row)
                now.act = .spilled
            }
            all.append(now)
        }
        input.forEach(feed)
        func flush() {
            now.output += now.boxes
            now.boxes = []
            now.row = nil
            now.act = .flushed
            all.append(now)
        }
        flush()
        if !now.waiting.isEmpty {
            let again = now.waiting
            now.waiting = []
            now.secondPass = true
            again.forEach(feed)
            flush()
        }
        return all
    }

    package var most: Int { moments.map(\.boxes.count).max() ?? 0 }
}
