import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// The pages each join in the figure reads, counted in the engine: two rows per leaf, as in the drawing.
@Test func joinFigureReadsThePagesTheEngineReads() async throws {
    let customers = JoinWalk.customers.joined().enumerated().map { "(\($0.offset + 1), '\($0.element)', '${pad}')" }.joined(separator: ", ")
    let orders = JoinWalk.orders.joined().map { "(\($0.id), \($0.customer), '${pad}')" }.joined(separator: ", ")
    let shots = try await engineShot("""
    const pad = 'x'.repeat(1500);
    const run = (indexed, on, where) => {
      const db = new Database(new Disk(), 100);
      db.exec('CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT, pad TEXT)');
      db.exec('CREATE TABLE orders(id INTEGER PRIMARY KEY, customer INTEGER, pad TEXT)');
      if (indexed) db.exec('CREATE INDEX orders_customer ON orders(customer)');
      db.exec(`INSERT INTO customer VALUES \(customers)`);
      db.exec(`INSERT INTO orders VALUES \(orders)`);
      const bytes = db.disk.bytes(), kind = n => bytes[(n - 1) * 4096];
      const children = root => {
        const at = (root - 1) * 4096, count = bytes[at + 3] << 8 | bytes[at + 4];
        const cells = Array.from({ length: count }, (_, i) => bytes[at + 12 + 2 * i] << 8 | bytes[at + 13 + 2 * i]);
        return [...cells.map(cell => getU32(bytes, at + cell)), getU32(bytes, at + 8)];
      };
      const leaves = [children(2), children(3)];
      const pager = db.connection('A').pager, page = pager.page.bind(pager), last = [0, 0], visits = [0, 0, 0];
      pager.page = n => {
        // Voltar à raiz é começar outra descida: a mesma folha depois dela é outra visita.
        for (const t of [0, 1]) {
          if (n === t + 2) last[t] = 0;
          if (leaves[t].includes(n) && last[t] !== n) { visits[t]++; last[t] = n; }
        }
        return page(n);
      };
      const seek = IndexCursor.prototype.seek;
      IndexCursor.prototype.seek = function (key) { visits[2]++; return seek.call(this, key); };
      const result = db.exec('SELECT c.name, o.id, o.pad FROM customer c JOIN orders o ON ' + on + where);
      IndexCursor.prototype.seek = seek;
      return { leaves: leaves.map(l => l.length), visits, rows: result.rows.length, plan: result.plan };
    };
    const equal = 'o.customer = c.id', apart = 'o.customer <= c.id AND o.customer >= c.id';
    return ['', ' WHERE c.id <= 1'].map(where => [run(false, apart, where), run(true, equal, where), run(false, equal, where)]);
    """, as: [[JoinShot]].self)
    for (outside, group) in zip([4, 1], shots) {
        for (way, shot) in zip(JoinWalk.Way.allCases, group) {
            let walk = JoinWalk(way, outside: outside), read = walk.read(through: walk.steps.count - 1)
            let kinds = [
                read.count { if case .customers = $0 { true } else { false } },
                read.count { if case .orders = $0 { true } else { false } },
                read.count { $0 == .index },
            ]
            #expect(shot.leaves == [JoinWalk.customers.count, JoinWalk.orders.count])
            #expect(shot.visits == kinds, "\(way) \(outside) \(shot.plan)")
            #expect(shot.rows == walk.steps.map(\.found.count).reduce(0, +))
        }
    }
}

private struct JoinShot: Decodable, Sendable { let leaves: [Int], visits: [Int], rows: Int, plan: [String] }

/// The chart's math against what SQLite reads: the snapshots for a million rows, which are in the
/// drawing, and a smaller table measured now.
@Test func accessCostFollowsSQLite() throws {
    for point in AccessCost.measured {
        #expect(abs(AccessCost.index(point.percent) / point.pages - 1) < 0.07, "\(point.percent)%")
    }
    try withDatabaseFolder { folder in
        let db = try SQLiteConnection(folder.appending(path: "cost.db"))
        // A small cache: on a table this size, the usual one would hold everything.
        db.run("PRAGMA cache_size = 10")
        db.run("CREATE TABLE s(id INTEGER PRIMARY KEY, t TEXT, g INT)")
        db.run("WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM c WHERE i < 50000) INSERT INTO s SELECT i, printf('%.*c', 85, 'x'), i * 7919 % 50000 FROM c")
        db.run("CREATE INDEX sg ON s(g)")
        let pages = Double(db.ints("SELECT count(*) FROM dbstat WHERE name = 's'")[0])
        for wanted in [50, 500, 2_500] {
            let index = Double(db.pagesRead("SELECT count(t) FROM s INDEXED BY sg WHERE g < \(wanted)"))
            #expect(abs(AccessCost.index(wanted: Double(wanted)) / index - 1) < 0.12, "\(wanted): \(index)")
            #expect(abs(AccessCost.covering(wanted: Double(wanted)) - Double(db.pagesRead("SELECT count(*) FROM s WHERE g < \(wanted)"))) <= 3)
            #expect(abs(pages - Double(db.pagesRead("SELECT count(t) FROM s NOT INDEXED WHERE g < \(wanted)"))) <= 3)
        }
    }
}

/// What the figure says about SQLite at both values of `active`.
@Test func estimateFigureFollowsSQLite() throws {
    try withDatabaseFolder { folder in
        let db = try SQLiteConnection(folder.appending(path: "active.db"))
        db.run("CREATE TABLE u(id INTEGER PRIMARY KEY, t TEXT, active INT)")
        db.run("WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM c WHERE i < \(ActiveEstimate.rows)) INSERT INTO u SELECT i, printf('%.*c', 85, 'x'), i % 100 <> 0 FROM c")
        db.run("CREATE INDEX ua ON u(active)")
        #expect([1, 0].flatMap { db.ints("SELECT count(*) FROM u WHERE active = \($0)") } == ActiveEstimate.real)
        // The plan uses the index for both, with and without the average.
        let plans = { [1, 0].map { db.column("EXPLAIN QUERY PLAN SELECT t FROM u WHERE active = \($0)", 3) == ["SEARCH u USING INDEX ua (active=?)"] } }
        #expect(plans() == ActiveEstimate(knowledge: .nothing).usesIndex)
        db.run("ANALYZE")
        #expect(db.column("SELECT stat FROM sqlite_stat1 WHERE idx = 'ua'") == ["\(ActiveEstimate.rows) \(ActiveEstimate(knowledge: .average).expected[0])"])
        #expect(plans() == ActiveEstimate(knowledge: .average).usesIndex)
        let read = [1, 0].map { db.pagesRead("SELECT count(t) FROM u INDEXED BY ua WHERE active = \($0)") } + [db.pagesRead("SELECT count(t) FROM u NOT INDEXED")]
        for (found, shown) in zip(read, ActiveEstimate.indexPages + [ActiveEstimate.scanPages]) {
            #expect(abs(Double(found) / Double(shown) - 1) < 0.03, "\(found) \(shown)")
        }
    }
}

/// VoiceOver asks for a higher or lower value on the screen's scale, and the slider moves one step
/// of the exponent.
@Test func theSpokenFractionIsTheOneOnScreen() {
    #expect([50.11872336272722, 12.4, 3.16, 0.1].map(AccessCost.shown) == [50, 12, 3.2, 0.1])
}

@Test func aLogSliderMovesByItsOwnStep() {
    #expect(LogSlider.moved(7, up: true, by: 1, in: 3...10) == 8)
    #expect(LogSlider.moved(3, up: false, by: 1, in: 3...10) == 3)
    #expect(LogSlider.moved(10, up: true, by: 1, in: 3...10) == 10)
}
