/// The catalog and the feed of chapter 3, and what each `MERGE` clause does with each row.
package struct MergeSketch: Sendable {
    package enum Missing: String, CaseIterable, Sendable { case disable, delete, nothing }
    package enum Group: Int, CaseIterable, Sendable { case matched, sourceOnly, targetOnly }
    /// The clause that takes the row, in the order it appears in the statement.
    package enum Clause: Int, Sendable { case update = 2, skip, insert, missing }

    /// The prices, in cents, by sku.
    package static let catalog = [1: 899_900, 2: 549_900, 3: 1_099_900, 4: 12_990, 5: 45_900, 6: 239_900, 7: 34_900, 8: 19_900, 9: 399_900, 10: 149_900]
    package static let feed = [1: 899_900, 2: 529_900, 3: 1_099_900, 5: 47_900, 11: 5_990, 12: 69_900]
    package static let skus = Array(1...12)

    package let missing: Missing
    package let skipFirst: Bool

    package init(missing: Missing, skipFirst: Bool = false) {
        self.missing = missing
        self.skipFirst = skipFirst
    }

    package static func group(_ sku: Int) -> Group { catalog[sku] == nil ? .sourceOnly : feed[sku] == nil ? .targetOnly : .matched }

    package func clause(_ sku: Int) -> Clause? {
        switch Self.group(sku) {
        case .matched: Self.catalog[sku] == Self.feed[sku] ? .skip : .update
        case .sourceOnly: .insert
        case .targetOnly: missing == .nothing ? nil : .missing
        }
    }

    /// What `RETURNING merge_action()` says about the row, or nothing if it doesn't appear.
    package func action(_ sku: Int) -> String? {
        switch clause(sku) {
        case .update: "UPDATE"
        case .insert: "INSERT"
        case .missing: missing == .delete ? "DELETE" : "UPDATE"
        case .skip, nil: nil
        }
    }

    /// Each line with the part of the statement it belongs to: 1 is the join, 2 to 5 the clauses, 6
    /// the RETURNING.
    package var sql: [(part: Int?, text: String)] {
        let update: [(part: Int?, text: String)] = [(2, "WHEN MATCHED AND c.price <> f.price THEN"), (2, "  UPDATE SET price = f.price")]
        let skip: [(part: Int?, text: String)] = [(3, "WHEN MATCHED THEN DO NOTHING")]
        var lines: [(part: Int?, text: String)] = [(nil, "MERGE INTO catalog c"), (1, "USING feed_supplier f ON f.sku = c.sku")]
        lines += skipFirst ? skip + update : update + skip
        lines += [(4, "WHEN NOT MATCHED THEN"), (4, "  INSERT (sku, name, price)"), (4, "  VALUES (f.sku, f.name, f.price)")]
        if missing != .nothing { lines += [(5, "WHEN NOT MATCHED BY SOURCE THEN"), (5, missing == .delete ? "  DELETE" : "  UPDATE SET active = false")] }
        return lines + [(6, "RETURNING merge_action(), c.sku")]
    }

    /// A clause without a condition ahead of another of the same group: the server rejects the statement.
    package static let unreachable = "42601"
}

/// Two visits to the same page at the same time, with three ways of writing.
package struct UpsertRaceSketch: Sendable {
    package enum Mode: CaseIterable, Sendable { case selectInsert, selectUpdate, onConflict }
    package struct Act: Sendable {
        /// 0 is session A, 1 is B.
        package let session: Int
        package let sql: String
        /// What comes back: a value read, an error code, or nothing if the statement is left waiting.
        package let answer: String?
        /// What happens to the other session when this one finishes.
        package var releases: String?
    }

    package let mode: Mode

    package init(_ mode: Mode) { self.mode = mode }

    package var page: String { mode == .selectUpdate ? "/" : "/contato" }
    package static let before = 120

    package var acts: [Act] {
        let read = "SELECT total FROM visit WHERE page = '\(page)'"
        let insert = "INSERT INTO visit (page, total) VALUES ('\(page)', 1)"
        let update = "UPDATE visit SET total = \(Self.before + 1) WHERE page = '\(page)'"
        let upsert = insert + " ON CONFLICT (page) DO UPDATE SET total = visit.total + 1"
        return switch mode {
        case .selectInsert: [Act(session: 0, sql: read, answer: ""), Act(session: 1, sql: read, answer: ""), Act(session: 0, sql: insert, answer: "ok"), Act(session: 1, sql: insert, answer: "23505")]
        case .selectUpdate: [Act(session: 0, sql: read, answer: "\(Self.before)"), Act(session: 1, sql: read, answer: "\(Self.before)"), Act(session: 0, sql: update, answer: "ok"), Act(session: 1, sql: update, answer: "ok")]
        case .onConflict: [Act(session: 0, sql: "BEGIN; " + upsert, answer: "ok"), Act(session: 1, sql: upsert, answer: nil), Act(session: 0, sql: "COMMIT", answer: "ok", releases: "ok")]
        }
    }

    /// The page counter after the two visits.
    package var total: Int { mode == .selectInsert ? 1 : mode == .selectUpdate ? Self.before + 1 : 2 }
}

/// A catalog row that matches two from the source, in four statements.
package struct DoubleMatchSketch: Sendable {
    package enum Command: CaseIterable, Sendable { case updateFrom, subquery, merge, aggregated }
    package struct Source: Identifiable, Sendable {
        package let origin: String
        package let price: String
        package var id: String { origin }
    }
    package enum Act: Sendable { case start, wrote, ignored, kept, grouped, failed }
    package struct Moment: Sendable {
        package let act: Act
        /// The source row the executor is reading.
        package let reading: Int?
        package let price: String
    }

    package static let original = "129.90"
    package let command: Command
    package let promoFirst: Bool

    package init(_ command: Command, promoFirst: Bool) {
        self.command = command
        self.promoFirst = promoFirst
    }

    package var source: [Source] {
        let rows = [Source(origin: "promo", price: "119.90"), Source(origin: "fornecedor", price: "139.90")]
        return promoFirst ? rows : rows.reversed()
    }
    package var fails: Bool { command == .subquery || command == .merge }
    package var cheapest: String { source.map(\.price).min()! }

    package var moments: [Moment] {
        let old = Self.original, start = Moment(act: .start, reading: nil, price: old)
        return switch command {
        case .updateFrom: [start, Moment(act: .wrote, reading: 0, price: source[0].price), Moment(act: .ignored, reading: 1, price: source[0].price)]
        case .subquery: [start, Moment(act: .kept, reading: 0, price: old), Moment(act: .failed, reading: 1, price: old)]
        case .merge: [start, Moment(act: .wrote, reading: 0, price: source[0].price), Moment(act: .failed, reading: 1, price: old)]
        case .aggregated: [start, Moment(act: .grouped, reading: 0, price: old), Moment(act: .grouped, reading: 1, price: old), Moment(act: .wrote, reading: nil, price: cheapest)]
        }
    }

    package var sql: [String] {
        switch command {
        case .updateFrom: ["UPDATE catalog c SET price = r.new_price", "FROM adjustment r WHERE r.product_id = c.sku"]
        case .subquery: ["UPDATE catalog c SET price =", "  (SELECT r.new_price FROM adjustment r", "   WHERE r.product_id = c.sku)", "WHERE c.sku = 4"]
        case .merge: ["MERGE INTO catalog c", "USING adjustment r ON r.product_id = c.sku", "WHEN MATCHED THEN", "  UPDATE SET price = r.new_price"]
        case .aggregated: ["UPDATE catalog c SET price = r.smallest", "FROM (SELECT product_id,", "             min(new_price) AS smallest", "      FROM adjustment GROUP BY product_id) r", "WHERE r.product_id = c.sku"]
        }
    }
}

/// The table and the snapshot that a statement with `WITH` reads from start to finish.
package struct SnapshotSketch: Sendable {
    package enum Example: CaseIterable, Sendable { case insert, twoUpdates }
    package struct Row: Hashable, Identifiable, Sendable {
        package let page: String
        package let total: Int
        package var id: String { page }
    }
    package struct Moment: Sendable {
        package let table: [Row]
        /// Nil between one statement and the next.
        package let snapshot: [Row]?
        /// What `RETURNING` has already handed out.
        package let returned: [String]
        /// What the counts have read so far, in the order they appear in the statement.
        package let read: [Int]
    }

    package static let pages = [Row(page: "/", total: 120), Row(page: "/produtos", total: 45)]
    package let example: Example

    package init(_ example: Example) { self.example = example }

    package var moments: [Moment] {
        let old = Self.pages
        switch example {
        case .insert:
            let grown = old + [Row(page: "/promo", total: 1)]
            return [
                Moment(table: old, snapshot: old, returned: [], read: []),
                Moment(table: grown, snapshot: old, returned: ["/promo"], read: []),
                Moment(table: grown, snapshot: old, returned: ["/promo"], read: [old.count, 1]),
                Moment(table: grown, snapshot: grown, returned: [], read: [grown.count]),
            ]
        case .twoUpdates:
            let changed = [Row(page: "/", total: 1000), old[1]]
            return [
                Moment(table: old, snapshot: old, returned: [], read: []),
                Moment(table: changed, snapshot: old, returned: ["a: 1000"], read: []),
                Moment(table: changed, snapshot: old, returned: ["a: 1000"], read: []),
                Moment(table: changed, snapshot: changed, returned: [], read: [1000]),
            ]
        }
    }
}

/// The file of a four-row table emptied in two ways, with an old transaction open.
package struct EmptyingSketch: Sendable {
    package enum Command: String, CaseIterable, Sendable { case delete = "DELETE", truncate = "TRUNCATE" }
    package struct Moment: Sendable {
        /// Each file with its rows: false is a live row, true one marked with `xmax`.
        package let files: [File]
        /// How many rows the old transaction read, if it has read yet.
        package let seen: Int?
        package let bytes: Int
    }
    package struct File: Identifiable, Sendable {
        package let id: Int
        package let tuples: [Bool]
        /// The file the table stopped using.
        package let old: Bool
    }

    package static let rows = 4
    package static let page = 8192
    package static let blank = File(id: 9, tuples: [], old: false)
    package let command: Command

    package init(_ command: Command) { self.command = command }

    package var sql: String { command == .delete ? "DELETE FROM job" : "TRUNCATE job" }

    /// Start, the statement, the commit, the old transaction's read, and the VACUUM after it ends.
    package var moments: [Moment] {
        let full = [Bool](repeating: false, count: Self.rows), dead = [Bool](repeating: true, count: Self.rows)
        let start = Moment(files: [File(id: 0, tuples: full, old: false)], seen: nil, bytes: Self.page)
        func now(_ files: [File], _ seen: Int?, _ bytes: Int) -> Moment { Moment(files: files, seen: seen, bytes: bytes) }
        switch command {
        case .delete:
            let marked = [File(id: 0, tuples: dead, old: false)]
            return [start, now(marked, nil, Self.page), now(marked, nil, Self.page), now(marked, Self.rows, Self.page), now([File(id: 0, tuples: [], old: false)], Self.rows, 0)]
        case .truncate:
            let empty = File(id: 1, tuples: [], old: false)
            return [start, now([File(id: 0, tuples: full, old: true), empty], nil, 0), now([empty], nil, 0), now([empty], 0, 0), now([empty], 0, 0)]
        }
    }
}
