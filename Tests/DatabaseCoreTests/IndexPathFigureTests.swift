import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// The pages of each route in the figure are the ones the reference cursors request from the pager.
@Test(arguments: IndexRoute.allCases)
func theRouteFigureReadsWhatTheCursorsRead(_ route: IndexRoute) async throws {
    func rows(_ page: IndexRoute.Page) -> String { "[" + page.rows.map { "['\($0.name)', \($0.id)]" }.joined(separator: ", ") + "]" }
    let leaves = (IndexRoute.indexLeaves + IndexRoute.tableLeaves).map { "\($0.number): \(rows($0))" }.joined(separator: ", ")
    let visits = try await runPieces("""
    const pager = new Pager(new Disk(), 64), leaves = {\(leaves)};
    while (pager.pageCount < 9) pager.allocate();
    const entry = ([name, id]) => encodeRecord([name, id]);
    for (const n of [5, 6]) fill(pager.page(n), PageKind.INDEX_LEAF, leaves[n].map(e => indexLeafCell(entry(e))), 0);
    fill(pager.page(3), PageKind.INDEX_INTERIOR, [indexInteriorCell(5, entry(['caio', 18]))], 6);
    for (const n of [7, 8, 9]) fill(pager.page(n), PageKind.TABLE_LEAF, leaves[n].map(([name, id]) => leafCell(id, encodeRecord([null, name]))), 0);
    fill(pager.page(2), PageKind.TABLE_INTERIOR, [interiorCell(7, \(IndexRoute.tableRoot.keys[0])), interiorCell(8, \(IndexRoute.tableRoot.keys[1]))], 9);
    const visits = [], read = pager.page.bind(pager);
    pager.page = n => { visits.push(n); return read(n); };
    const table = new Cursor(pager, 2), index = new IndexCursor(pager, 3), found = [];
    if ('\(route)' === 'scan') {
      for (let ok = table.first(); ok; ok = table.next()) if (table.record()[1] === 'ana') found.push(table.rowid());
    } else {
      index.seek(['ana']);
      for (; index.valid && index.key()[0] === 'ana'; index.next()) {
        if ('\(route)' === 'both' && !table.seek(index.key()[1])) throw new Error('sem linha');
        found.push(index.key()[1]);
      }
    }
    if (found.join() !== '7,31') throw new Error(found.join());
    return visits;
    """, as: [Int].self)
    #expect(visits == route.visits)
}

@Test(arguments: CompositeQuery.allCases)
func theCompositeFigureShowsTheSQLitePlan(_ query: CompositeQuery) throws {
    let entries = CompositeQuery.entries
    let table = """
    CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, city TEXT, balance REAL);
    CREATE INDEX customer_city_name ON customer (city, name);
    \(entries.map { "INSERT INTO customer VALUES (\($0.id), '\($0.name)', '\($0.city)', 0);" }.joined())
    """
    #expect(try sqlite3("\(table) EXPLAIN QUERY PLAN SELECT * FROM customer WHERE \(query.condition);").contains("`--\(query.plan)"))
    #expect(try sqlite3("\(table) SELECT group_concat(id, ' ') FROM (SELECT id FROM customer WHERE \(query.condition) ORDER BY id);")
        == query.wanted.map { entries[$0].id }.sorted().map(String.init).joined(separator: " "))
    // The figure's entries are in index order, and the range is what the indexable part of the
    // WHERE lets through.
    #expect(try sqlite3("\(table) SELECT group_concat(id, ' ') FROM (SELECT id FROM customer ORDER BY city, name, id);") == entries.map { "\($0.id)" }.joined(separator: " "))
    if let band = query.band {
        let served = query == .cityRange ? "city > 'N'" : query.condition
        #expect(try sqlite3("\(table) SELECT group_concat(id, ' ') FROM (SELECT id FROM customer WHERE \(served) ORDER BY city, name, id);") == entries[band].map { "\($0.id)" }.joined(separator: " "))
    }
}
