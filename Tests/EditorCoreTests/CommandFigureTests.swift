import Foundation
import Testing
@testable import EditorCore
@testable import EditorUI

/// The interactive figures of parts 3 and 4: every response the learner can trigger is the engine's.

private struct Spot: Decodable, Equatable {
    let row: Int, col: Int
    init(_ pos: TextPos) { (row, col) = (pos.row, pos.col) }
}

private func json(_ value: some Encodable) throws -> String { String(decoding: try JSONEncoder().encode(value), as: UTF8.self) }

@Test func walkerFigureStepsLikeTheKernel() async throws {
    struct Step: Decodable, Equatable { let code: Int; let at: Spot }
    for back in [false, true] {
        let steps = try await evaluate("""
        const w = new Walker(new Doc('um\\n\\noi', __reference), \(back ? "{ row: 2, col: 2 }" : "{ row: 0, col: 0 }"));
        return Array.from({ length: 7 }, () => ({ code: w.\(back ? "dec" : "inc")(), at: w.pos }));
        """, as: [Step].self)
        var walker = TextWalker(["um", "", "oi"], at: back ? TextPos(2, 2) : TextPos(0, 0))
        let mine = (0..<7).map { _ in Step(code: back ? walker.dec() : walker.inc(), at: Spot(walker.at)) }
        #expect(steps == mine)
        #expect(mine.map(\.code) == (back ? [0, 0, 1, 1, 0, 0, -1] : [0, 2, 1, 1, 0, 2, -1]))
    }
}

@Test func wordFigureStopsWhereTheEditorStops() async throws {
    struct Stop: Decodable, Equatable { let key: String; let from: Spot; let to: Spot; let ok: Bool }
    let lines = WordStopsFigure.lines, keys = WordWalk.keys + WordWalk.bigKeys
    let places = lines.enumerated().flatMap { row, line in (0..<max(line.count, 1)).map { TextPos(row, $0) } }
    let stops = try await evaluate("""
    const text = \(try json(lines)).join('\\n');
    const out = [];
    for (const key of \(try json(keys))) for (const [row, col] of \(try json(places.map { [$0.row, $0.col] }))) {
      const ed = new Editor(text, __reference);
      ed.cursor = { row, col };
      const m = __reference.wordMotion(new Doc(text, __reference), { row, col }, { key, count: null, want: col, op: null, arg: null, last: null });
      ed.send(key);
      out.push({ key, from: { row, col }, to: ed.cursor, ok: m.ok });
    }
    return out;
    """, as: [Stop].self)
    let mine = keys.flatMap { key in places.map { place in
        let walk = WordWalk(key, in: lines, from: place)
        return Stop(key: key, from: Spot(place), to: Spot(walk.to), ok: walk.ok)
    } }
    #expect(stops.count == mine.count)
    for (a, b) in zip(stops, mine) { #expect(a == b) }
}

@Test func charactersHaveTheClassesOfThePiece() async throws {
    let chars = Array("aZ09_ç.\"(- \t")
    let classes = try await evaluate("return \(try json(chars.map(String.init))).map(c => [__reference.charClass(c, false), __reference.charClass(c, true)]);", as: [[Int]].self)
    #expect(classes == chars.map { [CharClass($0, big: false).rawValue, CharClass($0, big: true).rawValue] })
}

@Test func bracketFigureFindsThePairOfThePiece() async throws {
    for line in [BracketWalk.nested, BracketWalk.quoted] {
        for start in Array(line).indices where "()".contains(Array(line)[start]) {
            let to = try await evaluate("""
            const ed = new Editor(\(try json([line]))[0], __reference);
            ed.cursor = { row: 0, col: \(start) };
            ed.send('%');
            return ed.cursor.col;
            """, as: Int.self)
            #expect((BracketWalk(line, from: start).pair ?? start) == to, "\(line) starting at \(start)")
        }
    }
    #expect(BracketWalk(BracketWalk.nested, from: 1).steps.map(\.open) == [1, 1, 1, 1, 2, 2, 1, 1, 1, 1, 0])
    #expect(BracketWalk(BracketWalk.quoted, from: 8).pair == nil)
}

@Test(arguments: ObjectSketch.samples)
func objectFigureTakesWhatThePieceTakes(line: String) async throws {
    struct Run: Decodable { let line: String; let col: Int; let from: Int?; let to: Int?; let register: String? }
    let length = line.count
    for key in ObjectSketch.keys {
        for op in ["d", "c", "y"] {
            let runs = try await evaluate("""
            return Array.from({ length: \(length) }, (_, col) => {
              const ed = new Editor(\(try json([line]))[0], __reference);
              ed.cursor = { row: 0, col };
              ed.send(\(try json([op + key]))[0]);
              const last = ed.trace.filter(t => t.range).pop();
              return { line: ed.lines()[0], col: ed.cursor.col, from: last ? last.range.start.col : null, to: last ? last.range.end.col : null, register: ed.register ? ed.register.text : null };
            });
            """, as: [Run].self)
            for (cursor, run) in runs.enumerated() {
                let sketch = ObjectSketch(key, in: line, cursor: cursor)
                let name = "\(op)\(key) em \(cursor) de \(line)"
                #expect(sketch.range?.lowerBound == run.from && sketch.range?.upperBound == run.to, "\(name)")
                #expect(sketch.range.map { String(sketch.line[$0]) } == run.register, "\(name): registrador")
                #expect(String(sketch.line(after: op)) == run.line, "\(name): line")
                #expect(sketch.landing(after: op) == run.col, "\(name): cursor")
            }
        }
    }
}

/// The whitespace before the quotes is part of `a"`, but from there the quotes are still ahead, as for `i"`.
@Test(arguments: ObjectSketch.samples)
func bothSizesOfAnObjectSayWhereItIs(line: String) {
    for cursor in 0..<line.count {
        for mark in ["\"", "("] {
            let inner = ObjectSketch("i" + mark, in: line, cursor: cursor), around = ObjectSketch("a" + mark, in: line, cursor: cursor)
            #expect(inner.isAhead == around.isAhead, "\(mark) at \(cursor) of \(line)")
        }
    }
}

/// The range the motion would give without the exceptions: from the cursor to where it goes, with
/// the last character included when it's inclusive. In `d3w` the `w` already comes with the
/// operator rule, which is that of `dw`.
@Test func exceptionsStartFromThePlainRange() async throws {
    struct Plain: Decodable { let to: Spot; let ok: Bool }
    for exception in RangeException.all {
        let edit = exception.edit
        let digits = edit.keys.filter(\.isNumber), motion = String(edit.keys.last ?? " ")
        let plain = try await evaluate("""
        const doc = new Doc(\(try json(edit.before)).join('\\n'), __reference);
        const m = { key: '\(motion)', count: \(digits.isEmpty ? "null" : digits), want: 0, op: \(edit.keys == "d3w" ? "'d'" : "null"), arg: null, last: null };
        const from = { row: \(edit.cursor.row), col: \(edit.cursor.col) };
        const got = 'hl'.includes('\(motion)') ? __reference.cursorMotion(doc, from, m) : __reference.wordMotion(doc, from, m);
        if (got && got.kind === 'inclusive') got.to.col++;
        return got ? { to: got.to, ok: got.ok } : { to: from, ok: false };
        """, as: Plain.self)
        guard case .chars(let start, let end) = exception.plain else {
            #expect(!plain.ok, "\(edit.keys) had nowhere to go")
            continue
        }
        let forward = (plain.to.row, plain.to.col) > (edit.cursor.row, edit.cursor.col)
        #expect(Spot(forward ? start : end) == Spot(edit.cursor), "\(edit.keys): starts at the cursor")
        #expect(Spot(forward ? end : start) == plain.to, "\(edit.keys): goes up to \(plain.to)")
    }
}

@Test func readerFigureAnswersLikeThePiece() async throws {
    struct Read: Decodable { let status: String; let count: Int?; let op: String?; let motion: String?; let arg: String? }
    for sketch in ReaderSketch.all {
        let reads = try await evaluate("""
        const keys = \(try json(sketch.keys));
        return keys.map((_, i) => { const p = __reference.parseCommand(keys.slice(0, i + 1)); return { status: p.status, ...(p.command || {}) }; });
        """, as: [Read].self)
        #expect(reads.map(\.status) == sketch.answers.map(\.rawValue), "\(sketch.keys)")
        guard let last = reads.last, last.status == "done" else { continue }
        let all = sketch.keys.count
        let counts = [ReaderSketch.Slot.count, .innerCount].compactMap { Int(sketch.text(in: $0, after: all)) }
        #expect(last.count == (counts.isEmpty ? nil : counts.reduce(1, *)), "\(sketch.keys): contagem")
        #expect((last.op ?? "") == sketch.text(in: .op, after: all) && (last.motion ?? "") == sketch.text(in: .motion, after: all) && (last.arg ?? "") == sketch.text(in: .char, after: all))
    }
}

@Test(arguments: [HistoryStory.stacks, UndoTree.stack])
func undoFiguresKeepTheStacksOfThePiece(story: HistoryStory) async throws {
    struct Shot: Decodable { let text: String; let col: Int; let done: Int; let undone: Int }
    let known = story.steps.dropFirst().filter { !$0.keys.hasPrefix("g") }
    let shots = try await evaluate("""
    const ed = new Editor(\(try json([story.steps[0].text]))[0], __reference);
    ed.cursor = { row: 0, col: \(story.steps[0].cursor) };
    return \(try json(known.map(\.keys))).map(keys => { ed.send(keys); return { text: ed.lines()[0], col: ed.cursor.col, done: ed.history.done.length, undone: ed.history.undone.length }; });
    """, as: [Shot].self)
    for (step, shot) in zip(known, shots) {
        #expect(step.text == shot.text && step.cursor == shot.col, "\(step.keys): \(shot)")
        #expect(step.done.count == shot.done && step.undone.count == shot.undone, "\(step.keys): \(shot)")
    }
    #expect(story.steps.allSatisfy { Set($0.done + $0.undone).count == $0.done.count + $0.undone.count })
}

/// The tree's states are those of Vim 9.1 with the same keys: `docs/gotchas/editor.md` says how to check.
@Test func undoTreeKeepsWhatTheStackDrops() {
    #expect(UndoTree.steps.map(\.state) == [0, 1, 0, 2, 1, 0, 1, 2])
    #expect(UndoTree.steps.map(\.keys) == UndoTree.stack.steps.map(\.keys))
    #expect(UndoTree.stack.steps.contains { $0.dropped == [1] })
}

@Test func dotFigureRepeatsLikeTheEditor() async throws {
    for inner in [true, false] {
        for a in 0..<5 {
            for b in 0..<5 {
                let line = try await evaluate("""
                const ed = new Editor('verde verde verde', __reference);
                const go = (word, letter) => { ed.cursor = { row: 0, col: ed.lines()[0].split(' ').slice(0, word).join(' ').length + (word ? 1 : 0) + letter }; };
                go(0, 2); ed.send('\(inner ? "ciw" : "cw")azul<Esc>');
                go(1, \(a)); ed.send('.');
                go(2, \(b)); ed.send('.');
                return ed.lines()[0];
                """, as: String.self)
                #expect(DotSketch.words([2, a, b], inner: inner).map { $0.kept + $0.typed }.joined(separator: " ") == line)
            }
        }
    }
}

@Test func onlySavingBesideIsAlwaysWhole() {
    let times = stride(from: 0, through: 1, by: 0.01)
    #expect(times.allSatisfy { SaveSketch(.beside, at: $0).file?.whole == true })
    #expect(times.contains { SaveSketch(.over, at: $0).file.map { $0.old == 0 && $0.new == 0 } == true })
    #expect(times.contains { SaveSketch(.over, at: $0).file.map { !$0.whole && $0.new > 0 } == true })
    #expect(times.contains { SaveSketch(.beside, at: $0, synced: false).file == nil })
    // write returns before the text is on disk: when overwriting, only fsync guarantees the new text.
    #expect(SaveSketch(.over, at: 0.8).file == nil)
    #expect(SaveSketch(.over, at: 1).file == .init(old: 0, new: 1))
    #expect(SaveSketch(.over, at: 1, synced: false).file == nil)
    #expect(!SaveSketch(.beside, at: 0.6).asideIsCertain)
    #expect(SaveSketch(.beside, at: 0.8).asideIsCertain && !SaveSketch(.beside, at: 0.8, synced: false).asideIsCertain)
}
