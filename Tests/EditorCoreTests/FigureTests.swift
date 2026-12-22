import AppKit
import Foundation
import JavaScriptCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI
import Testing
@testable import EditorCore
@testable import EditorUI

/// As figuras dos capítulos: o que elas mostram é o que o editor de referência faz, e todo bloco
/// `figure` do texto tem desenho.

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

private func texts(_ language: AppLanguage) throws -> [(String, String)] {
    try EditorPart.allCases.flatMap { try Reading.loadAll(from: resources, part: $0, language: language) }.map { ($0.id, $0.text) }
        + allCheckpoints(language).flatMap { [($0.id, $0.summary), ($0.id, $0.reading?.text ?? "")] }
}

private func codeBlocks(_ text: String) -> [(info: String, body: String)] {
    MarkdownText.blocks(text).compactMap { if case .code(let info, let body) = $0 { (info, body) } else { nil } }
}

/// Cada figura aparece uma vez, com legenda, na mesma ordem nos dois idiomas, e todo bloco cercado
/// é uma figura ou TypeScript: um diagrama de caracteres não volta sem alguém perceber.
@Test func everyFigureIsUsedOnce() throws {
    var orders: [[String]] = []
    for language in AppLanguage.allCases {
        var used: [String] = []
        for (id, text) in try texts(language) {
            for (info, body) in codeBlocks(text) {
                guard info != "ts" else { continue }
                let name = info.hasPrefix("figure ") ? String(info.dropFirst("figure ".count)) : info
                #expect(EditorFigure(rawValue: name) != nil, "\(id) [\(language.rawValue)]: bloco \"\(info)\" sem figura")
                #expect(!body.isEmpty && !body.contains("\n"), "\(id) [\(language.rawValue)]: legenda de \(name)")
                used.append(name)
            }
        }
        #expect(used.sorted() == EditorFigure.allCases.map(\.rawValue).sorted())
        orders.append(used)
    }
    #expect(orders[0] == orders[1])
}

/// Com `FIGURES=<pasta>`, grava uma foto de cada figura, nas larguras de um capítulo e do painel.
@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["FIGURES"] != nil))
func photographFigures() async throws {
    let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["FIGURES"]!)
    for language in AppLanguage.allCases {
        for (info, body) in try texts(language).flatMap({ codeBlocks($0.1) }) where info.hasPrefix("figure ") {
            let name = String(info.dropFirst("figure ".count))
            let panel = name.hasPrefix("command-grammar") || name.hasPrefix("command-words")
            for (width, dark, scale) in [(panel ? 290 : 780, true, 1.0), (panel ? 240 : 388, language == .pt, 1.0), (panel ? 290 : 780, false, 1.5)] as [(CGFloat, Bool, CGFloat)] {
                let view = MarkdownText(text: "```\(info)\n\(body)\n```", size: panel ? 13.5 : 17)
                    .environment(\.pieceFigures, EditorFigureView.all)
                    .environment(\.appLanguage, language)
                    .environment(\.textScale, scale)
                    .frame(width: width)
                    .padding(12)
                    .background(dark ? Color(hex: 0x1E1E1E) : .white)
                let host = NSHostingView(rootView: view)
                let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 24, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                window.contentView = host
                for _ in 0..<3 {
                    host.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(20))
                    window.setContentSize(host.fittingSize)
                }
                let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let file = "\(name)-\(language.rawValue)-\(Int(width))\(scale > 1 ? "-big" : "")\(dark ? "" : "-light").png"
                try #require(bitmap.representation(using: .png, properties: [:])).write(to: folder.appending(path: file))
            }
        }
    }
}
