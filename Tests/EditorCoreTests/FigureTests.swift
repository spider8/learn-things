import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import EditorCore
@testable import EditorUI

/// As figuras dos capítulos: o que elas mostram é o que o editor de referência faz, e as
/// citações no texto quem cobra é o FigureTests.

/// Roda um JavaScript num contexto com o motor de referência e decodifica o JSON que ele devolve.
func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces), ("reference", sources.reference)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

private struct EngineRun: Decodable {
    struct Pos: Decodable { let row: Int, col: Int }
    struct Range: Decodable { let kind: String; let start: Pos; let end: Pos?; let first: Int?; let last: Int? }
    let lines: [String]
    let cursor: Pos
    let mode: String
    let register: String
    let range: Range?
}

private func extract(_ span: TextSpan, from lines: [String]) -> String {
    switch span {
    case .lines(let first, let last): lines[first...last].map { $0 + "\n" }.joined()
    case .chars: lines.enumerated().map { row, line in
        String(line.enumerated().filter { span.contains(row: row, col: $0.offset) }.map(\.element))
    }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

@Test(arguments: EditExample.all.indices)
func figureExamplesMatchTheEngine(index: Int) async throws {
    let example = EditExample.all[index]
    let lines = String(decoding: try JSONEncoder().encode(example.before), as: UTF8.self)
    let run = try await evaluate("""
    const ed = new Editor(\(lines).join('\\n') + '\\n', __reference);
    ed.cursor = { row: \(example.cursor.row), col: \(example.cursor.col) };
    ed.want = \(example.cursor.col);
    ed.send(\(PieceRunner.jsString(example.keys)));
    const last = ed.trace.filter(t => t.range).pop();
    return { lines: ed.lines(), cursor: ed.cursor, mode: ed.mode, register: ed.register ? ed.register.text : '', range: last ? last.range : null };
    """, as: EngineRun.self)
    #expect(run.lines == example.after, "\(example.keys)")
    #expect(TextPos(run.cursor.row, run.cursor.col) == example.landing, "\(example.keys): cursor")
    #expect((run.mode == "insert") == example.inserting, "\(example.keys): modo")
    #expect(run.register == example.register, "\(example.keys): registrador")
    let taken: TextSpan? = run.range.map { range in
        range.end.map { .chars(TextPos(range.start.row, range.start.col), TextPos($0.row, $0.col)) } ?? .lines(range.first ?? -1, range.last ?? -1)
    }
    #expect(taken == example.taken, "\(example.keys): trecho")
    if let taken = example.taken { #expect(extract(taken, from: example.before) == example.register, "\(example.keys): o trecho não é o registrador") }
    if let added = example.added { #expect(extract(added, from: example.after) == example.register, "\(example.keys): a colagem não é o registrador") }
}
