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
private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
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

@Test func gapFigureWorksLikeThePiece() async throws {
    struct Shot: Decodable { let chars: [String]; let gapStart: Int; let gapEnd: Int }
    let shots = try await evaluate("""
    const gap = new GapBuffer('umdois', 4);
    gap.moveGap(2);
    const shots = [];
    const shot = () => shots.push({ chars: gap.chars.slice(), gapStart: gap.gapStart, gapEnd: gap.gapEnd });
    shot();
    for (const [at, text] of [[2, ' '], [3, 'e'], [1, 'x'], [7, 'y'], [8, 'z']]) { gap.insert(at, text); shot(); }
    return shots;
    """, as: [Shot].self)
    var sketch = GapSketch(before: "um", gap: 4, after: "dois")
    var mine = [sketch]
    for (at, char) in [(2, " "), (3, "e"), (1, "x"), (7, "y"), (8, "z")] as [(Int, Character)] {
        sketch.move(at - sketch.gapStart)
        sketch.type(char)
        mine.append(sketch)
    }
    #expect(shots.count == mine.count)
    for (a, b) in zip(shots, mine) {
        #expect(a.chars == b.cells.map { $0.char.map(String.init) ?? "" })
        #expect(a.gapStart == b.gapStart && a.gapEnd == b.gapEnd)
        #expect(Set(b.cells.map(\.id)).count == b.cells.count, "ids repetidos")
    }
}

@Test func gapFigureCountsCopies() {
    var sketch = GapSketch(before: "um", gap: 1, after: "dois")
    sketch.move(3)
    #expect(sketch.copied == 3)
    sketch.type("a")
    #expect(sketch.copied == 0)
    sketch.type("b")
    #expect(sketch.copied == 7, "o array cheio copia o texto inteiro")
    #expect(sketch.text == "umdoiabs")
}

@Test func pieceFigureWorksLikeThePiece() async throws {
    struct Piece: Decodable { let source: String; let start: Int; let length: Int }
    struct Shot: Decodable { let added: String; let pieces: [Piece] }
    let shots = try await evaluate("""
    const table = new PieceTable(\(PieceRunner.jsString(PieceSketch.original)));
    const shot = () => JSON.parse(JSON.stringify({ added: table.added, pieces: table.pieces }));
    const shots = [shot()];
    table.insert(2, ' e'); shots.push(shot());
    table.insert(4, ' mais'); shots.push(shot());
    table.delete(10, 15); shots.push(shot());
    return shots;
    """, as: [Shot].self)
    let mine = shots.map { shot in
        PieceSketch(added: shot.added, pieces: shot.pieces.map { .init(added: $0.source == "added", start: $0.start, end: $0.start + $0.length) })
    }
    #expect(mine == [.opened, .inserted, .typedOn, .deleted])
    #expect(mine.map(\.text) == ["um dois tres", "um e dois tres", "um e mais dois tres", "um e mais tres"])
}

@Test func lineIndexFigureFindsRows() {
    let sketch = LineIndexSketch("um\ndois\ntres")
    #expect(sketch.starts == [0, 3, 8])
    #expect((0..<12).map(sketch.row(of:)) == [0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2])
}
