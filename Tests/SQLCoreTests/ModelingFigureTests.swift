import Foundation
import Testing
@testable import SQLCore

/// The figures of chapter 12, against the course server. Everything runs in a transaction that is
/// rolled back.
extension DatabaseTests {
    private typealias Rows = (_ sql: String) async throws -> [[String]]

    private static func chapter12(_ body: (Rows) async throws -> Void) async throws {
        let c = try grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = c12, public; SET LOCAL timezone = 'America/Sao_Paulo'")
        try await body { sql in try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
        _ = try await c.exec("ROLLBACK")
    }

    /// How many index searches the plan made, and how many rows were read and discarded.
    private static func searches(_ rows: Rows, _ sql: String) async throws -> (searches: Int, discarded: Int) {
        let json = try await rows("EXPLAIN (ANALYZE, FORMAT JSON) \(sql)")[0][0]
        func add(_ node: [String: Any]) -> (Int, Int) {
            let below = (node["Plans"] as? [[String: Any]] ?? []).map(add), loops = (node["Actual Loops"] as? NSNumber)?.intValue ?? 1
            return (below.reduce(node["Index Searches"] as? Int ?? 0) { $0 + $1.0 },
                    below.reduce(((node["Rows Removed by Filter"] as? NSNumber)?.intValue ?? 0) * loops) { $0 + $1.1 })
        }
        let plan = try #require(((try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])?.first)?["Plan"] as? [String: Any])
        return add(plan)
    }

    @Test func theTreeIsStoredLikeThat() async throws {
        try await Self.chapter12 { rows in
            let stored = TreeStore.stored.sorted { $0.id < $1.id }
            #expect(try await rows("SELECT id, name, parent_id FROM categories ORDER BY id") == stored.map { ["\($0.id)", $0.name, $0.parent.map(String.init) ?? ""] })
            #expect(try await rows("SELECT id, path FROM cat_path ORDER BY id") == stored.map { ["\($0.id)", $0.path] })
            #expect(try await rows("SELECT id, lft, rgt FROM cat_nested ORDER BY id") == stored.map { ["\($0.id)", "\($0.left)", "\($0.right)"] })
            let pairs = try await rows("SELECT descendant_id, ancestor_id FROM cat_closure ORDER BY descendant_id, depth DESC")
            #expect(pairs == stored.flatMap { row in row.ancestors.map { ["\(row.id)", "\($0)"] } })
        }
    }

    @Test func eachTreeReadsWithThatManySearches() async throws {
        try await Self.chapter12 { rows in
            _ = try await rows("CREATE INDEX figura_parent ON categories (parent_id)")
            for setting in ["seqscan", "hashjoin", "mergejoin", "bitmapscan", "material", "memoize"] { _ = try await rows("SET LOCAL enable_\(setting) = off") }
            let queries: [(TreeStore.Shape, TreeStore.Operation, String)] = [
                (.adjacency, .subtree, "WITH RECURSIVE s AS (SELECT id, name FROM categories WHERE id = 1 UNION ALL SELECT c.id, c.name FROM s JOIN categories c ON c.parent_id = s.id) SELECT * FROM s"),
                (.adjacency, .ancestors, "WITH RECURSIVE s AS (SELECT id, name, parent_id FROM categories WHERE id = 10 UNION ALL SELECT c.id, c.name, c.parent_id FROM s JOIN categories c ON c.id = s.parent_id) SELECT * FROM s"),
                (.path, .subtree, "SELECT * FROM cat_path WHERE path <@ '1'"),
                (.path, .ancestors, "SELECT * FROM cat_path WHERE path @> '7.9.10'"),
                (.nested, .subtree, "SELECT d.* FROM cat_nested x JOIN cat_nested d ON d.lft BETWEEN x.lft AND x.rgt WHERE x.id = 1"),
                (.nested, .ancestors, "SELECT a.* FROM cat_nested x JOIN cat_nested a ON x.lft BETWEEN a.lft AND a.rgt WHERE x.id = 10"),
                (.closure, .subtree, "SELECT c.name FROM cat_closure cc JOIN categories c ON c.id = cc.descendant_id WHERE cc.ancestor_id = 1"),
                (.closure, .ancestors, "SELECT c.name FROM cat_closure cc JOIN categories c ON c.id = cc.ancestor_id WHERE cc.descendant_id = 10"),
            ]
            for (shape, operation, sql) in queries {
                let store = TreeStore(shape, operation), found = try await Self.searches(rows, sql)
                #expect(found.searches == store.cost.main + store.cost.names, "\(shape) \(operation)")
                #expect(found.discarded == store.stages.last?.discarded.count, "\(shape) \(operation)")
                #expect(try await rows(sql).count == (operation == .subtree ? 6 : 3))
            }
        }
    }

    /// The two writes, each one on the stored tree: how many rows change and how the table ends up.
    @Test(arguments: [TreeStore.Operation.insert, .move])
    func eachTreeWritesThatManyRows(_ operation: TreeStore.Operation) async throws {
        try await Self.chapter12 { rows in
            func written(_ sql: String) async throws -> Int { try await Int(rows("WITH w AS (\(sql) RETURNING 1) SELECT count(*) FROM w")[0][0])! }
            func cost(_ shape: TreeStore.Shape) -> Int { let cost = TreeStore(shape, operation).cost; return cost.main + cost.names }
            let after = (operation == .insert ? TreeStore.inserted : TreeStore.moved).sorted { $0.id < $1.id }

            // In nested sets the unique constraint is only checked at the end of the command.
            let nested = operation == .insert
                ? ["UPDATE cat_nested SET rgt = rgt + 2, lft = CASE WHEN lft > 7 THEN lft + 2 ELSE lft END WHERE rgt >= 7", "INSERT INTO cat_nested VALUES (16, 'Tablets', 7, 8)"]
                : ["""
                    UPDATE cat_nested SET lft = CASE WHEN lft BETWEEN 2 AND 7 THEN lft + 12 WHEN lft BETWEEN 8 AND 19 THEN lft - 6 ELSE lft END,
                                          rgt = CASE WHEN rgt BETWEEN 2 AND 7 THEN rgt + 12 WHEN rgt BETWEEN 8 AND 19 THEN rgt - 6 ELSE rgt END
                    WHERE rgt >= 2 AND lft < 20
                    """]
            var count = 0
            for sql in nested { count += try await written(sql) }
            #expect(count == cost(.nested))
            #expect(try await rows("SELECT id, lft, rgt FROM cat_nested ORDER BY id") == after.map { ["\($0.id)", "\($0.left)", "\($0.right)"] })

            #expect(try await written(operation == .insert ? "INSERT INTO cat_path VALUES (16, 'Tablets', '1.2.16')" : "UPDATE cat_path SET path = '7' || subpath(path, 1) WHERE path <@ '1.2'") == cost(.path))
            #expect(try await rows("SELECT id, path FROM cat_path ORDER BY id") == after.map { ["\($0.id)", $0.path] })

            let adjacency = try await written(operation == .insert ? "INSERT INTO categories VALUES (16, 'Tablets', 2)" : "UPDATE categories SET parent_id = 7 WHERE id = 2")
            #expect(adjacency == cost(.adjacency))
            let closure = operation == .insert
                ? ["INSERT INTO cat_closure VALUES (1, 16, 2), (2, 16, 1), (16, 16, 0)"]
                : ["DELETE FROM cat_closure WHERE descendant_id IN (2, 3, 4) AND ancestor_id NOT IN (2, 3, 4)",
                   "INSERT INTO cat_closure SELECT a.ancestor_id, s.descendant_id, a.depth + s.depth + 1 FROM cat_closure a CROSS JOIN cat_closure s WHERE a.descendant_id = 7 AND s.ancestor_id = 2"]
            count = operation == .insert ? adjacency : 0
            for sql in closure { count += try await written(sql) }
            #expect(count == cost(.closure))
            let pairs = try await rows("SELECT descendant_id, ancestor_id FROM cat_closure ORDER BY descendant_id, depth DESC")
            #expect(pairs == after.flatMap { row in row.ancestors.map { ["\(row.id)", "\($0)"] } })
        }
    }

    @Test func theSalaryAnswersAsTheFigureSays() async throws {
        try await Self.chapter12 { rows in
            for day in [10, 45, 100] {
                for (known, condition) in [(50.5, "recorded @> timestamptz '2025-02-20 12:00-03'"), (2.5, "recorded @> timestamptz '2025-01-03 12:00-03'"), (120, "upper_inf(recorded)")] {
                    let found = try await rows("SELECT salary::int FROM salaries_bitemporal WHERE employee_id = 8 AND valid @> date '\(CourseDay.iso(day))' AND \(condition)")
                    #expect(found == SalaryVersion.answer(SalaryVersion.after, on: Double(day), asOf: known).map { [["\($0.salary)"]] } ?? [])
                }
            }
            #expect(try await rows("SELECT count(*) FROM salaries_bitemporal WHERE employee_id = 8") == [["\(SalaryVersion.after.count)"]])
        }
    }

    @Test func thePricePeriodsAnswerAsTheFigureSays() async throws {
        try await Self.chapter12 { rows in
            _ = try await rows("CREATE TABLE figura_showcase (product_id int, period tstzrange, FOREIGN KEY (product_id, PERIOD period) REFERENCES price_hist (product_id, PERIOD valid_period))")
            func state(_ sql: String) async throws -> String? {
                _ = try await rows("SAVEPOINT s")
                do { _ = try await rows(sql); _ = try await rows("ROLLBACK TO s"); return nil } catch {
                    _ = try await rows("ROLLBACK TO s")
                    return String("\(error)".prefix(5))
                }
            }
            for history in PriceHistory.all {
                let stored = try await rows("SELECT (price * 100)::int, lower(valid_period)::date, upper(valid_period)::date FROM price_hist WHERE product_id = \(history.product) ORDER BY 2")
                #expect(stored == history.prices.map { ["\($0.cents)", CourseDay.iso(Int($0.span.start)), $0.span.end.map { CourseDay.iso(Int($0)) } ?? ""] })
                for start in [-31, -10, 0, 59, 120] {
                    let promotion = DaySpan(Double(start), Double(start + 31)), shelf = DaySpan(Double(start), Double(start + 184))
                    func range(_ span: DaySpan) -> String { "'[\(CourseDay.iso(Int(span.start))) 00:00-03, \(CourseDay.iso(Int(span.end!))) 00:00-03)'" }
                    let price = try await state("INSERT INTO price_hist VALUES (\(history.product), 1, \(range(promotion)))")
                    #expect((price == nil) == history.conflicts(promotion).isEmpty, "price at \(start): \(price ?? "went in")")
                    let window = try await state("INSERT INTO figura_showcase VALUES (\(history.product), \(range(shelf)))")
                    #expect((window == nil) == (history.uncovered(shelf) == nil), "vitrine em \(start): \(window ?? "entrou")")
                }
            }
        }
    }

    /// The simulation's leaves against those of the real indexes, with 50,000 rows. The v4 keys are random.
    @Test func theLeavesGrowLikeTheServers() async throws {
        try await Self.chapter12 { rows in
            for (key, type, value) in [(LeafGrowth.Key.bigint, "bigint", "g"), (.v4, "uuid", "gen_random_uuid()"), (.v7, "uuid", "uuidv7()")] {
                _ = try await rows("CREATE TABLE figura_ids (id \(type) PRIMARY KEY)")
                _ = try await rows("INSERT INTO figura_ids SELECT \(value) FROM generate_series(1, 49900) g")
                let mark = try await rows("SELECT pg_current_wal_insert_lsn()")[0][0]
                _ = try await rows("INSERT INTO figura_ids SELECT \(value) FROM generate_series(49901, 50000) g")
                let found = try await rows("""
                    SELECT count(*), round(avg(100 - 100.0 * free_size / page_size)), count(*) FILTER (WHERE (page_header(get_raw_page('figura_ids_pkey', b::int))).lsn > '\(mark)')
                    FROM generate_series(1, pg_relation_size('figura_ids_pkey') / 8192 - 1) b, bt_page_stats('figura_ids_pkey', b::int) WHERE type = 'l'
                    """)[0].map { Double($0)! }
                let last = LeafGrowth(key).moments.last!, slack = key == .v4 ? 0.06 : 0.01
                #expect(abs(Double(last.fill.count) - found[0]) <= found[0] * slack, "\(key): \(found[0]) folhas")
                #expect(abs(last.average * 100 - found[1]) <= 4, "\(key): \(found[1])% cheias")
                #expect(abs(Double(last.touched.count) - found[2]) <= (key == .v4 ? 14 : 1), "\(key): \(found[2]) tocadas")
                _ = try await rows("DROP TABLE figura_ids")
            }
        }
    }

    /// Both sessions read `pago`; the second writes after the first.
    @Test func theLateUpdateEndsAsTheFigureSays() async throws {
        try await Self.chapter12 { rows in
            _ = try await rows("UPDATE sm_orders SET status = 'enviado' WHERE id = 2")
            #expect(try await rows("UPDATE sm_orders SET status = 'cancelado' WHERE id = 2 AND status = 'pago' RETURNING id").isEmpty)
            _ = try await rows("SAVEPOINT s")
            await #expect(throws: (any Error).self) { _ = try await rows("UPDATE sm_orders SET status = 'cancelado' WHERE id = 2") }
            _ = try await rows("ROLLBACK TO s")
            _ = try await rows("ALTER TABLE sm_orders DISABLE TRIGGER sm_orders_transition")
            #expect(try await rows("UPDATE sm_orders SET status = 'cancelado' WHERE id = 2 RETURNING id") == [["2"]])
        }
    }
}
