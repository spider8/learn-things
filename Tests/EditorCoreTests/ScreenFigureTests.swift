import Foundation
import PieceCore
import Testing
@testable import EditorCore

/// The screen and mode figures, against the reference editor.

private struct Random: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 29)
    }
}

private func json(_ value: some Encodable) throws -> String { String(decoding: try JSONEncoder().encode(value), as: UTF8.self) }

@Test(arguments: [["abcdef", "ab", "", "abcdef"], ["um", "dois", "tres", "quatro", "cinco", "seis", "sete"], (1...12).map { "linha \($0)" }])
func miniEditorPressesKeysLikeTheEngine(lines: [String]) async throws {
    struct Shot: Decodable { let lines: [String]; let row: Int; let col: Int; let want: Int; let top: Int; let rows: [String] }
    var random = Random(state: 11)
    let keys = (0..<300).map { _ in ["h", "l", "0", "$", "j", "j", "j", "k", "k", "gg", "G", "x", "dd"].randomElement(using: &random)! }
    let shots = try await evaluate("""
    let ed, view;
    const fresh = () => { ed = new Editor(\(try json(lines)).join('\\n') + '\\n', __reference); view = { top: 0, left: 0, width: 20, height: 4 }; };
    fresh();
    return \(try json(keys)).map((key, i) => {
      if (i % 25 === 0) fresh();
      ed.send(key);
      const screen = __reference.layoutScreen(ed.doc, view, ed.cursor);
      view = screen.view;
      return { lines: ed.lines(), row: ed.cursor.row, col: ed.cursor.col, want: ed.want === Infinity ? -1 : ed.want, top: view.top, rows: screen.rows };
    });
    """, as: [Shot].self)
    var mini = MiniEditor(lines, height: 4)
    for (i, shot) in shots.enumerated() {
        if i % 25 == 0 { mini = MiniEditor(lines, height: 4) }
        mini.press(keys[i])
        #expect(mini.lines == shot.lines && mini.cursor == TextPos(shot.row, shot.col) && mini.top == shot.top && mini.rows == shot.rows, "tecla \(i): \(keys[i])")
        #expect(mini.want == (shot.want == -1 ? MiniEditor.endOfLine : shot.want), "want depois da tecla \(i): \(keys[i])")
    }
}

@Test func viewportFigureScrollsAsTheTextSays() {
    var mini = MiniEditor((1...12).map { "linha \($0)" }, height: 4)
    var tops: [Int] = []
    for row in [0, 3, 4, 5, 4, 2, 1, 11] {
        mini.jump(to: row)
        tops.append(mini.top)
    }
    #expect(tops == [0, 0, 1, 2, 2, 2, 1, 8])
}

@Test func repaintFigureCountsRows() {
    let words = ["um", "dois", "tres", "quatro", "cinco", "seis", "sete"]
    func press(_ key: String, from row: Int = 1) -> RepaintSketch {
        var mini = MiniEditor(words, cursor: TextPos(row, 0), height: 5)
        let old = mini.rows
        mini.press(key)
        return RepaintSketch(from: old, to: mini.rows)
    }
    #expect(press("l").changed == [] && press("l").written == [])
    #expect(press("x").changed == [1] && press("x").scrolled == nil)
    let dd = press("dd")
    #expect(dd.changed == [1, 2, 3, 4] && dd.written == [4] && dd.scrolled?.region == 1...4 && dd.scrolled?.by == 1)
    let down = press("j", from: 4)
    #expect(down.changed == [0, 1, 2, 3, 4] && down.written == [4] && down.scrolled?.region == 0...4)
    #expect(press("G").changed.count == 5 && press("G").written == [3, 4])
}

/// Pushing the band and writing only what's missing does give the new screen.
@Test func repaintFigureRebuildsTheScreen() {
    var random = Random(state: 5)
    var mini = MiniEditor((1...20).map { "linha \($0)" }, height: 5)
    for _ in 0..<400 {
        let old = mini.rows
        mini.press(["l", "x", "dd", "j", "j", "k", "k", "G", "gg"].randomElement(using: &random)!)
        let paint = RepaintSketch(from: old, to: mini.rows)
        var screen = old
        if let move = paint.scrolled {
            for row in move.region where move.region.contains(row + move.by) { screen[row] = old[row + move.by] }
        }
        for row in paint.written { screen[row] = mini.rows[row] }
        #expect(screen == mini.rows)
        #expect(paint.written.count <= paint.changed.count)
    }
}

@Test func tabFigureMatchesScreenColumn() async throws {
    let lines = (0...5).map(TabSketch.line)
    let columns = try await evaluate("""
    return \(try json(lines)).map(line => Array.from({ length: line.length + 1 }, (_, i) => __reference.screenColumn(line, i)));
    """, as: [[Int]].self)
    #expect(lines.map { let tabs = TabSketch($0); return tabs.cells.map(\.column) + [tabs.end] } == columns)
    #expect(columns[1] == [0, 1, 4, 5, 8, 9])
    #expect(lines.map { line in TabSketch(line).cells.first { $0.char == "\t" }!.width } == [4, 3, 2, 1, 4, 3])
}

@Test func modeFigureFollowsTheEngine() async throws {
    struct Shot: Decodable { let line: String; let col: Int; let mode: String; let pending: Bool }
    var random = Random(state: 3)
    var keys: [[String]] = []
    for _ in 0..<150 {
        var sketch = ModeSketch(), run: [String] = []
        for _ in 0..<14 {
            let key = ModeSketch.keys.randomElement(using: &random)!
            // The figure only lets you press <CR> on the command line.
            guard key != "<CR>" || sketch.state == .command else { continue }
            sketch.press(key)
            run.append(key)
        }
        keys.append(run)
    }
    let shots = try await evaluate("""
    return \(try json(keys)).map(run => {
      const ed = new Editor('cor = verde\\n', __reference);
      ed.cursor = { row: 0, col: 6 };
      ed.want = 6;
      return run.map(key => { ed.send(key); return { line: ed.lines()[0], col: ed.cursor.col, mode: ed.mode, pending: ed.pending.length > 0 }; });
    });
    """, as: [[Shot]].self)
    for (run, seen) in zip(keys, shots) {
        var sketch = ModeSketch()
        for (i, key) in run.enumerated() {
            sketch.press(key)
            let shot = seen[i], what = run[...i].joined(separator: " ")
            #expect(String(sketch.line) == shot.line && sketch.column == shot.col, "\(what): texto ou cursor")
            let state: ModeSketch.State = shot.mode == "insert" ? .insert : shot.mode == "command" ? .command : shot.pending ? .waiting : .normal
            #expect(sketch.state == state, "\(what): estado")
        }
    }
}

@Test func insertEntriesMatchTheEngine() async throws {
    struct Shot: Decodable { let lines: [String]; let row: Int; let col: Int; let after: Int }
    let shots = try await evaluate("""
    return \(try json(InsertEntry.all.map(\.key))).map(key => {
      const ed = new Editor(\(try json(InsertEntry.line)) + '\\n', __reference);
      ed.cursor = { row: 0, col: \(InsertEntry.cursor) };
      ed.send(key);
      const seen = { lines: ed.lines(), row: ed.cursor.row, col: ed.cursor.col };
      ed.send('<Esc>');
      return { ...seen, after: ed.cursor.col };
    });
    """, as: [Shot].self)
    for (entry, shot) in zip(InsertEntry.all, shots) {
        #expect(entry.lines == shot.lines && entry.row == shot.row && entry.column == shot.col && entry.afterEscape == shot.after, "\(entry.key)")
    }
}

@Test func modemFigureDoesTheSumOfTheText() {
    #expect(ModemSketch.seconds(letters: ModemSketch.rows * ModemSketch.columns, baud: 300) == 64)
    #expect(abs(ModemSketch.seconds(letters: 80, baud: 300) - 2.7) < 0.04)
    #expect(ModemSketch.seconds(letters: 1920, baud: 9600) == 2)
}

@Test func stateFigureFollowsTheEngine() async throws {
    struct Shot: Decodable, Equatable {
        let lines: [String], col: Int, want: Int, mode: String, pending: String, register: String, search: String, change: String, undo: Int, redo: Int
    }
    let tape = EditorMoment.tape
    #expect(tape.map(\.key).joined() == "f:wcwazul<Esc>u<C-r>")
    let shots = try await evaluate("""
    const ed = new Editor('\(EditorMoment().line)\\n\(EditorMoment.second)\\n', __reference);
    return \(try json(tape.map(\.key))).map(key => {
      ed.send(key);
      return {
        lines: ed.lines(), col: ed.cursor.col, want: ed.want, mode: ed.mode, pending: ed.pending.join(''),
        register: ed.register ? ed.register.text : '', search: ed.lastFind ? ed.lastFind.key + ed.lastFind.ch : '',
        change: ed.lastChange ? __reference.dotKeys(ed.lastChange, null).join('') : '', undo: ed.history.done.length, redo: ed.history.undone.length,
      };
    });
    """, as: [Shot].self)
    for (moment, shot) in zip(tape, shots) {
        let drawn = Shot(lines: [moment.line, EditorMoment.second], col: moment.column, want: moment.want, mode: moment.inserting ? "insert" : "normal", pending: moment.pending, register: moment.register, search: moment.search, change: moment.change, undo: moment.undo, redo: moment.redo)
        #expect(drawn == shot, "depois de \(moment.key)")
    }
}

@Test func controlFigureClearsTheTwoTopBits() {
    #expect(ControlSketch.all.map { ControlSketch($0.letter).code } == [0x5b, 0x4d, 0x49, 0x48, 0x52])
    #expect(ControlSketch.all.map { ControlSketch($0.letter).sent } == [0x1b, 0x0d, 0x09, 0x08, 0x12])
    // The lowercase letter only differs in one of the cleared bits.
    #expect(ControlSketch("m").sent == ControlSketch("M").sent)
    #expect(ControlSketch.bits(0x5b) == [true, false, true, true, false, true, true])
}
