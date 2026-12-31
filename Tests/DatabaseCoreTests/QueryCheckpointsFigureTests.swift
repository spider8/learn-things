import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// The figures of the query checkpoints show what the reference engine does.

@Test func schemaFigureShowsWhatTheEngineStores() async throws {
    let engine = PocketEngine(sources: sources)
    #expect(await engine.open(bytes: nil, mine: [], language: .en) == .opened)
    for row in SchemaRow.example {
        guard case .result(let result) = await engine.exec(row.sql, language: .en) else {
            Issue.record("\(row.sql) did not run")
            return
        }
        #expect(result.ok)
    }
    let overview = try #require(await engine.overview())
    #expect(overview.schema.map(\.name) == SchemaRow.example.map(\.name))
    #expect(SchemaRow.example.map(\.columns) == ["id INTEGER PRIMARY KEY, name TEXT", "name"])
    for (stored, row) in zip(overview.schema, SchemaRow.example) {
        #expect(stored.type == row.type)
        #expect(stored.table == row.table)
        #expect(stored.root == row.root)
        #expect(stored.sql == row.sql)
        #expect(overview.pages.first { $0.n == row.root }?.pageKind == row.page)
    }
}

@Test func joinFigureShowsTheRowsOfBothJoins() async throws {
    let outside = JoinExample.outside.map { "[\($0.id), '\($0.name)']" }.joined(separator: ",")
    let inside = JoinExample.inside.map { "[\($0.id), \($0.person), \($0.total)]" }.joined(separator: ",")
    let joins = try await evaluate("""
        const refs = (table, names) => names.map(name => ({ table, name }));
        const outer = () => new Rows(refs('p', ['id', 'name']), [\(outside)]);
        const inner = () => new Rows(refs('o', ['id', 'person', 'total']), [\(inside)]);
        const column = index => ({ kind: 'column', index });
        const on = { kind: 'binary', op: '=', left: column(0), right: column(3) };
        return [new NestedLoopJoin(outer(), inner(), on), new HashJoin(outer(), inner(), column(0), column(1))]
          .map(join => drain(join).map(row => row.map(v => typeof v === 'string' ? `'${v}'` : String(v))));
        """, as: [[[String]]].self)
    #expect(joins == [JoinExample.joined, JoinExample.joined])
}

@Test func operatorFigureFollowsEachRequest() async throws {
    struct Shot: Decodable { let calls: [Int], score: Int? }
    let rows = PullRun.scores.map { "[\($0.map(String.init) ?? "null")]" }.joined(separator: ",")
    let shots = try await evaluate("""
        const shots = [], calls = [0, 0, 0, 0];
        const watch = (op, at, shoot) => {
          const next = op.next.bind(op);
          op.next = () => {
            calls[at]++;
            const row = next();
            if (shoot) shots.push({ calls: [...calls], score: row && row[0] });
            return row;
          };
          return op;
        };
        const score = { kind: 'column', index: 0 };
        const scan = watch(new Rows([{ table: 'person', name: 'score' }], [\(rows)]), 3);
        const filter = watch(new Filter(scan, { kind: 'binary', op: '>', left: score, right: { kind: 'literal', value: 5 } }), 2, true);
        const sort = watch(new Sort(filter, [{ expr: score, desc: true }]), 1);
        drain(watch(new Limit(sort, \(PullRun.count)), 0, true));
        return shots;
        """, as: [Shot].self)
    let steps = PullRun.steps
    #expect(steps.dropFirst().map(\.calls) == shots.map(\.calls))
    // While the Sort fills up, the row that arrived is the last one stored; afterwards, the last
    // one that left.
    let arrived = zip(steps, steps.dropFirst()).map { before, after in
        after.held.count > before.held.count ? after.held.last : after.out.count > before.out.count ? after.out.last : nil
    }
    #expect(arrived.map { $0.flatMap { PullRun.scores[$0] } } == shots.map(\.score))
    #expect(steps.last?.held.map { PullRun.scores[$0] } == [6])
}

/// Runs some JavaScript in a context with the reference engine and decodes the JSON it returns.
private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("sql", sources.sql), ("query", sources.query)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        ctx.evaluateScript("function drain(op) { const out = []; op.open(); for (let r = op.next(); r; r = op.next()) out.push(r); op.close(); return out; }")
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}
