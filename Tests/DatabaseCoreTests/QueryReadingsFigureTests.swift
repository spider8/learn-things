import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// As figuras das leituras de consultas mostram o que as peças de referência fazem.

private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let scripts = [
        ("kernel", sources.kernel), ("pieces", sources.pieces), ("sql", sources.sql), ("query", sources.query), ("wal", sources.wal),
        ("closer", sources.closer), ("alter", sources.alter), ("shm", sources.shm), ("commands", sources.commands),
    ]
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

@Test func joinFigureWorksLikeThePiece() async throws {
    struct Shot: Decodable { let row: String?, customer: Int, orders: Int }
    let customers = JoinSketch.customers.enumerated().map { "[\($0.offset + 1), '\($0.element)']" }.joined(separator: ", ")
    let orders = JoinSketch.orders.enumerated().map { "[\($0.offset + 1), \($0.element.customer), \($0.element.total)]" }.joined(separator: ", ")
    let shots = try await evaluate("""
    const calls = { customer: 0, orders: 0 };
    const scan = (name, columns, rows) => {
      let at = 0;
      return {
        columns: columns.map(c => ({ table: name, name: c })),
        open() { at = 0; }, close() {},
        next() { calls[name]++; return rows[at++] ?? null; },
      };
    };
    const column = index => ({ kind: 'column', table: '', name: '', index });
    const root = new Project(new HashJoin(scan('customer', ['id', 'name'], [\(customers)]), scan('orders', ['id', 'customer', 'total'], [\(orders)]),
      column(0), column(1)), [column(1), column(4)], ['name', 'total']);
    const shots = [];
    const shot = row => { shots.push({ row: row && row.join(', '), ...calls }); calls.customer = calls.orders = 0; return row; };
    root.open();
    shot(null);
    while (shot(root.next()));
    return shots;
    """, as: [Shot].self)
    #expect(shots.map(\.row) == JoinSketch.calls.map { $0.order.map(JoinSketch.result) })
    #expect(shots.map(\.customer) == JoinSketch.calls.map(\.customerCalls))
    #expect(shots.map(\.orders) == JoinSketch.calls.map(\.orderCalls))
}

@Test func truthTableFigureMatchesTheEvaluator() async throws {
    let answers = try await evaluate("""
    const values = [1, 0, null];
    return ['AND', 'OR'].map(op => values.flatMap(a => values.map(b => truth(binary(op, a, b)))));
    """, as: [[Bool?]].self)
    let values = TruthTable.values
    #expect(answers == [TruthTable.and, TruthTable.or].map { op in values.flatMap { a in values.map { op(a, $0) } } })
}

@Test func cityFigureAnswersLikeTheEvaluator() async throws {
    let conditions = CityFilter.conditions.map(PieceRunner.jsString).joined(separator: ", ")
    let cities = CityFilter.cities.map { $0.map(PieceRunner.jsString) ?? "null" }.joined(separator: ", ")
    let answers = try await evaluate("""
    const layout = [{ table: 'customer', name: 'city' }];
    return [\(conditions)].map(condition => {
      const where = bind(parse('SELECT city FROM customer WHERE ' + condition).where, layout);
      return [\(cities)].map(city => truth(evaluate(where, [city])));
    });
    """, as: [[Bool?]].self)
    #expect(answers == CityFilter.conditions.indices.map { condition in CityFilter.cities.map { CityFilter.answer(condition, $0) } })
}

@Test func queryFigureFollowsTheQuery() async throws {
    struct Run: Decodable { let parsed: [String], positions: [Int], plan: [String], operators: [String], low: Int, inclusive: Bool }
    let run = try await evaluate("""
    const db = new Database();
    db.exec(\(PieceRunner.jsString(QuerySketch.table)));
    db.exec(\(PieceRunner.jsString(QuerySketch.index)));
    const select = parse(\(PieceRunner.jsString(QuerySketch.sql)));
    const pager = db.connection('A').pager;
    const built = buildSelect(select, new Catalog(pager), pager);
    const layout = \(QuerySketch.columns).map(name => ({ table: 'customer', name }));
    const item = select.items[0].expr, where = select.where;
    const operators = [];
    let last;
    for (let op = built.root; op; op = op.child) { operators.push(op.constructor.name); last = op; }
    return {
      parsed: [item.kind, item.name, where.kind, where.op, where.left.kind, where.left.name, where.right.kind, String(where.right.value)],
      positions: [bind(item, layout).index, bind(where, layout).left.index],
      plan: built.plan, operators, low: last.low.value, inclusive: last.low.inclusive,
    };
    """, as: Run.self)
    #expect(run.parsed == ["column", "name", "binary", ">", "column", "age", "literal", "30"])
    #expect(run.positions == [1, 3])
    #expect(run.plan == [QuerySketch.plan])
    #expect(run.operators == QuerySketch.operators.map { String($0.prefix { $0 != "(" }) })
    #expect(run.low == 30 && !run.inclusive)
}

@Test func schemaFigureIsWhatTheCatalogWrites() async throws {
    let pocket = PocketEngine(sources: sources)
    _ = await pocket.open(bytes: nil, mine: [], language: .en)
    for sql in [QuerySketch.table, QuerySketch.index] {
        guard case .result(let result) = await pocket.exec(sql, language: .en), result.ok else {
            Issue.record("não rodou: \(sql)")
            return
        }
    }
    let schema = try #require(await pocket.overview()).schema
    #expect(schema.map { SchemaRow(type: $0.type, name: $0.name, table: $0.table, root: $0.root, sql: $0.sql) } == QuerySketch.schema)
}
