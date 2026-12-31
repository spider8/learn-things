import Foundation
import Testing
@testable import SQLCore

/// The figures of chapter 21: the count of the join search, without a server.
struct JoinSearchCountTests {
    /// Redoes the search level by level, with bit masks, and compares with the formulas.
    @Test(arguments: JoinSearch.Shape.allCases) func theFormulasCountTheSearch(_ shape: JoinSearch.Shape) {
        for n in JoinSearch.tables {
            func neighbors(_ i: Int) -> Int { shape == .complete ? ((1 << n) - 1) & ~(1 << i) : ((i > 0 ? 1 << (i - 1) : 0) | (i < n - 1 ? 1 << (i + 1) : 0)) }
            func touches(_ a: Int, _ b: Int) -> Bool { (0..<n).contains { a & (1 << $0) != 0 && neighbors($0) & b != 0 } }
            var kept = Set((0..<n).map { 1 << $0 }), pairs = 0
            for mask in 1..<(1 << n) where mask.nonzeroBitCount > 1 {
                var part = (mask - 1) & mask, ways = 0
                while part > 0 {
                    let rest = mask ^ part
                    if part < rest, kept.contains(part), kept.contains(rest), touches(part, rest) { ways += 1 }
                    part = (part - 1) & mask
                }
                if ways > 0 { kept.insert(mask) }
                pairs += ways
            }
            #expect(pairs == JoinSearch.pairs(n, shape), "\(n) \(shape)")
            for size in 1...n { #expect(kept.count { $0.nonzeroBitCount == size } == JoinSearch.sets(n, size: size, shape)) }
        }
    }
}

extension DatabaseTests {
    /// Where the server stops, by what each command reaches: `PREPARE` goes up to the rewriter, and
    /// `EXPLAIN`, up to the planner.
    private static func stop(_ c: PGConnection, _ sql: String) async -> (station: QueryJourney.Station?, error: PGError?) {
        func failure(_ command: String) async -> PGError? {
            do { _ = try await c.exec("BEGIN; \(command)") } catch { _ = try? await c.exec("ROLLBACK"); return error as? PGError }
            _ = try? await c.exec("ROLLBACK; DEALLOCATE ALL")
            return nil
        }
        if let error = await failure("PREPARE figura AS \(sql)") { return (error.code == "42601" ? .parser : .analyzer, error) }
        if let error = await failure("EXPLAIN \(sql)") { return (.planner, error) }
        if let error = await failure(sql) { return (.executor, error) }
        return (nil, nil)
    }

    @Test func theJourneysStopWhereTheServerStops() async throws {
        let c = try Self.grader(fresh: true)
        _ = try await c.exec("SET search_path = c21, public")
        for journey in QueryJourney.all {
            let found = await Self.stop(c, journey.sql)
            #expect(found.station == journey.stop, "\(journey.sql)")
            #expect(found.error?.code == journey.failure?.state && found.error?.message == journey.failure?.message, "\(journey.sql)")
            if case .rows(let rows, let total) = journey.forms.last! {
                let real = try await c.exec(journey.sql).rows.map { $0.map { $0 ?? "" }.joined(separator: " · ") }
                #expect(real.count == total && rows.allSatisfy(real.contains), "\(journey.sql)")
            }
            for case .tree(let nodes) in journey.forms {
                for node in nodes {
                    switch node.fact {
                    case .column(let number, let type):
                        let table = journey.sql.contains("v_delivered_sp") ? "v_delivered_sp" : "products"
                        let real = try await c.exec("SELECT attnum, atttypid::regtype FROM pg_attribute WHERE attrelid = '\(table)'::regclass AND attname = '\(node.code)'").rows
                        #expect(real == [["\(number)", type]])
                    case .rows(let cost, let count):
                        let plan = try await c.exec("EXPLAIN \(journey.sql)").rows.map { $0[0]! }
                        #expect(plan.contains { $0.contains(node.code) && $0.contains("..\(cost) rows=\(count) ") }, "\(node.code): \(plan)")
                    default: break
                    }
                }
            }
        }
        for guess in StageGuess.all {
            let found = await Self.stop(c, guess.sql)
            #expect(found.station == guess.stop && found.error?.code ?? "00000" == guess.state, "\(guess.sql)")
        }
        #expect(try await c.exec("SELECT oprcode FROM pg_operator WHERE oid IN ('=(int,int)'::regoperator, '/(int,int)'::regoperator) ORDER BY oprcode::text").rows.map { $0[0] } == ["int4div", "int4eq"])
    }

    @Test(arguments: [false, true]) func theRowsArePulledLikeTheServers(_ sorted: Bool) async throws {
        let c = try Self.grader(fresh: true), order = sorted ? " ORDER BY price" : ""
        let stock = try await c.exec("SELECT stock, (SELECT count(*) FROM products) FROM products ORDER BY ctid LIMIT 8").rows
        #expect(stock.map { $0[0] } == PullStory.stock.map { "\($0)" } && stock[0][1] == "\(PullStory.table)")
        for limit in 1...PullStory.stock.count {
            let story = PullStory(sorted: sorted, limit: limit)
            let result = try? await c.exec("SELECT id, 100 / stock FROM products\(order) LIMIT \(limit)").rows
            #expect((result == nil) == story.fails && (result?.count ?? story.moments.last!.sent) == story.moments.last!.sent)
            // Without the division, the plan gets to the end and counts how many rows the scan delivered.
            let plan = try await c.exec("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id, stock FROM products\(order) LIMIT \(limit)").rows.map { $0[0]! }
            #expect(plan.contains { $0.contains("Seq Scan") && $0.contains("rows=\(sorted ? PullStory.table : limit)") }, "\(plan)")
        }
    }

    @Test func theJoinCostsAreTheServers() async throws {
        let c = try Self.grader(fresh: true)
        func has(_ path: JoinSearch.Path, _ sql: String, collapse: Int = 8) async throws {
            let plan = try await c.exec("SET join_collapse_limit = \(collapse); EXPLAIN \(sql)").rows.map { $0[0]! }
            #expect(plan.contains { $0.contains("..\(path.cost) rows=\(path.rows) ") }, "\(path): \(plan)")
        }
        let three = "SELECT count(*) FROM order_items i JOIN orders p ON p.id = i.order_id JOIN customers c ON c.id = p.customer_id WHERE c.state = 'AM'"
        try await has(JoinSearch.items, "SELECT * FROM order_items")
        try await has(JoinSearch.orders, "SELECT * FROM orders")
        try await has(JoinSearch.customers, "SELECT * FROM customers WHERE state = 'AM'")
        try await has(JoinSearch.ordersCustomers, three)
        try await has(JoinSearch.fromOrdersCustomers, three)
        try await has(JoinSearch.itemsOrders, three, collapse: 1)
        try await has(JoinSearch.fromItemsOrders, three, collapse: 1)
        _ = try await c.exec("RESET join_collapse_limit")
    }

    @Test(arguments: IdleSession.Level.allCases) func theIdleSessionHoldsWhatTheServerSays(_ level: IdleSession.Level) async throws {
        let s = try await Sessions(["A"], setup: "CREATE TABLE products (id int PRIMARY KEY, stock int); INSERT INTO products VALUES (1, 12)")
        let scripts: [[IdleSession.Command]] = [
            [.select, .update, .fail, .begin, .select, .update, .fail, .select, .rollback],
            [.begin, .update, .savepoint, .select, .fail, .rollbackTo, .commit],
            [.begin, .savepoint, .update, .savepoint, .update, .fail, .rollbackTo, .select, .rollback],
            [.begin, .savepoint, .fail, .rollbackTo, .commit],
            [.begin, .savepoint, .select, .rollbackTo, .fail, .rollbackTo, .fail, .commit],
        ]
        let sql: [IdleSession.Command: String] = [
            .begin: "BEGIN ISOLATION LEVEL \(level.rawValue)", .select: "SELECT * FROM products", .update: "UPDATE products SET stock = stock WHERE id = 1",
        ]
        for script in scripts {
            var session = IdleSession(level: level)
            for command in script {
                session.send(command)
                _ = try? await s.run("A", sql[command] ?? command.rawValue)
                let pid = s.pids["A"]!
                let found = try await s.watcher.exec("""
                    SELECT state, backend_xid IS NOT NULL OR backend_xmin IS NOT NULL, backend_xmin IS NOT NULL,
                           (SELECT count(*) FROM pg_locks WHERE pid = \(pid) AND locktype = 'transactionid'),
                           (SELECT coalesce(string_agg(mode, ',' ORDER BY mode), '') FROM pg_locks WHERE pid = \(pid) AND relation = 'figura.products'::regclass)
                    FROM pg_stat_activity WHERE pid = \(pid)
                    """).rows[0].map { $0 ?? "" }
                #expect(found == [session.state.name, session.holdsHorizon ? "t" : "f", session.snapshot ? "t" : "f", "\(session.xids)", session.locks.joined(separator: ",")],
                        "\(level.rawValue): \(session.log.map(\.rawValue).joined(separator: "; "))")
            }
        }
        try await s.close()
    }
}
