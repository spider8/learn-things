import Foundation
import LearnCore
import PieceCore
import Testing
@testable import EditorCore

/// The part 1 figures: what they show comes from the reference structures.

// MARK: - Bytes and characters

@Test func utf8FigureWritesTheRealBytes() {
    for scalar in "u\nç€😀\u{7FF}\u{800}\u{FFFF}\u{10FFFF}".unicodeScalars {
        #expect(Utf8Sketch(scalar).bytes.map(\.value) == Array(String(scalar).utf8), "\(scalar)")
    }
    let sketch = Utf8Sketch("ç")
    #expect(sketch.bytes == [.init(prefix: "110", payload: "00011"), .init(prefix: "10", payload: "100111")])
    #expect(sketch.name == "U+00E7" && Utf8Sketch("😀").name == "U+1F600" && Utf8Sketch("u").name == "U+0075")
}

@Test func characterCountsMatchTheSource() {
    let counts = ["ç", "c\u{327}", "😀", "👍🏽", "🇧🇷", "👨‍👩‍👧"].map(CharacterCounts.init)
    #expect(counts.map(\.bytes) == [2, 3, 4, 8, 8, 18])
    #expect(counts.map(\.units.count) == [1, 2, 2, 4, 4, 8])
    #expect(counts.map(\.points.count) == [1, 2, 1, 2, 2, 5])
    #expect(counts.map(\.graphemes) == [1, 1, 1, 1, 1, 1])
    #expect(counts[2].units == [0xD83D, 0xDE00])
    for count in counts { #expect(count.owners.count == count.units.count) }
}

/// `x` with the cursor in the middle of the emoji: the course's editor deletes one unit and leaves
/// half a pair.
@Test func deletingHalfAnEmojiMatchesTheEngine() async throws {
    struct Run: Decodable { let units: [Int] }
    for text in ["😀", "👍🏽", "🇧🇷"] {
        let count = CharacterCounts(text)
        for column in count.units.indices {
            let run = try await evaluate("""
            const ed = new Editor(\(PieceRunner.jsString(text)) + '\\n', __reference);
            ed.cursor = { row: 0, col: \(column) };
            ed.send('x');
            return { units: ed.lines()[0].split('').map(c => c.charCodeAt(0)) };
            """, as: Run.self)
            #expect(String(decoding: run.units.map(UInt16.init), as: UTF16.self) == count.afterDeleting(column))
        }
    }
}

// MARK: - Gap buffer, piece table and index

@Test func gapFigureWorksLikeThePiece() async throws {
    struct Shot: Decodable { let chars: [String]; let gapStart: Int; let gapEnd: Int }
    let shots = try await evaluate("""
    const gap = new GapBuffer('um dois tres', 4);
    gap.moveGap(3);
    const shots = [];
    const shot = () => shots.push({ chars: gap.chars.slice(), gapStart: gap.gapStart, gapEnd: gap.gapEnd });
    shot();
    for (const [at, text] of [[3, 'e'], [4, ' '], [1, 'x'], [15, 'y'], [16, 'z']]) { gap.insert(at, text); shot(); }
    gap.delete(4, 5); shot();
    return shots;
    """, as: [Shot].self)
    var sketch = GapSketch(before: "um ", gap: 4, after: "dois tres")
    var mine = [sketch]
    for (at, char) in [(3, "e"), (4, " "), (1, "x"), (15, "y"), (16, "z")] as [(Int, Character)] {
        sketch.move(to: at)
        sketch.type(char)
        mine.append(sketch)
    }
    // In the figure, deleting removes the letter before the gap, without going to it.
    sketch.move(to: 5)
    sketch.erase()
    #expect(sketch.copied == 0)
    mine.append(sketch)
    #expect(shots.count == mine.count)
    for (a, b) in zip(shots.dropLast(), mine) {
        #expect(a.chars == b.cells.map { $0.char.map(String.init) ?? "" })
        #expect(a.gapStart == b.gapStart && a.gapEnd == b.gapEnd)
        #expect(Set(b.cells.map(\.id)).count == b.cells.count, "ids repetidos")
    }
    let last = try #require(shots.last)
    #expect(last.chars.enumerated().filter { !(last.gapStart..<last.gapEnd).contains($0.offset) }.map(\.element).joined() == sketch.text)
    #expect(last.gapStart == sketch.gapStart && last.gapEnd == sketch.gapEnd)
}

@Test func gapFigureCountsCopies() {
    var sketch = GapSketch(before: "um", gap: 1, after: "dois")
    sketch.move(to: 5)
    #expect(sketch.copied == 3)
    sketch.type("a")
    #expect(sketch.copied == 0)
    sketch.type("b")
    #expect(sketch.copied == 7, "o array cheio copia o texto inteiro")
    #expect(sketch.total == 10)
    #expect(sketch.text == "umdoiabs")
}

@Test func pieceFigureWorksLikeThePiece() async throws {
    struct Piece: Decodable { let source: String; let start: Int; let length: Int }
    struct Shot: Decodable { let added: String; let pieces: [Piece] }
    var random = SplitMix(seed: 7)
    var edits: [(Int, Int, String)] = [(2, 0, " e"), (4, 0, " mais"), (10, 5, "")]
    var length = 14
    for _ in 0..<120 {
        let at = Int(random.next() % UInt64(length + 1))
        if random.next() % 3 == 0, at < length {
            let count = min(1 + Int(random.next() % 4), length - at)
            edits.append((at, count, ""))
            length -= count
        } else {
            // Half the time it continues where the last insert stopped.
            let follows = random.next() % 2 == 0 ? edits.last.flatMap { $0.2.isEmpty ? nil : $0.0 + $0.2.count } : nil
            edits.append((follows ?? at, 0, "xy"))
            length += 2
        }
    }
    let list = edits.map { "[\($0.0), \($0.1), \(PieceRunner.jsString($0.2))]" }.joined(separator: ",")
    let shots = try await evaluate("""
    const table = new PieceTable(\(PieceRunner.jsString(PieceSketch.original)));
    const shot = () => JSON.parse(JSON.stringify({ added: table.added, pieces: table.pieces }));
    const shots = [shot()];
    for (const [at, count, text] of [\(list)]) { if (count) table.delete(at, at + count); else table.insert(at, text); shots.push(shot()); }
    return shots;
    """, as: [Shot].self)
    var sketch = PieceSketch()
    for (i, shot) in shots.enumerated() {
        if i > 0 {
            let (at, count, text) = edits[i - 1]
            if count > 0 { sketch.delete(at, at + count) } else { sketch.insert(at, text) }
        }
        #expect(shot.added == sketch.added, "edit \(i)")
        #expect(shot.pieces.map { "\($0.source) \($0.start) \($0.start + $0.length)" } == sketch.pieces.map { "\($0.added ? "added" : "original") \($0.start) \($0.end)" }, "edit \(i)")
        #expect(Set(sketch.pieces.map(\.id)).count == sketch.pieces.count, "repeated ids in edit \(i)")
        if i < 4 { #expect(sketch == PieceSketch.moments[i]) }
    }
    #expect(PieceSketch.moments.map(\.text) == ["um dois tres", "um e dois tres", "um e mais dois tres", "um e mais tres"])
    #expect(PieceSketch.moments.map(\.outcome) == [.opened, .split, .grew, .removed(cut: 1, gone: 0)])
}

private struct SplitMix: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Test func lineIndexFigureFindsRows() {
    let sketch = LineIndexSketch(LineIndexSketch.example)
    #expect(sketch.starts == [0, 3, 8])
    #expect((0..<12).map(sketch.row(of:)) == [0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2])
}

@Test func lineIndexEditsMatchThePiece() async throws {
    let text = LineIndexSketch.example
    let edits = [LineIndexEdit(text, insert: "a", at: 2), LineIndexEdit(text, insert: "\n", at: 5), LineIndexEdit(text, deleteFrom: 1, to: 5)]
    let starts = try await evaluate("""
    return [['insert', 2, 'a'], ['insert', 5, '\\n'], ['delete', 1, 5]].map(([what, a, b]) => {
      const index = new LineIndex(\(PieceRunner.jsString(text)));
      index[what](a, b);
      return index.starts;
    });
    """, as: [[Int]].self)
    #expect(edits.map { $0.new.map(\.value) } == starts)
    for edit in edits { #expect(edit.after.starts == edit.new.map(\.value)) }
    #expect(edits[1].new.map(\.fate) == [.kept, .kept, .born, .shifted(1)])
    #expect(edits[2].old.map(\.fate) == [.kept, .gone, .shifted(-4)])
    #expect(edits[2].after.text == "uis\ntres")
}

// MARK: - As contas

@Test func growthFigureCountsTheCopies() {
    let expected: [(Int, Bool, Int, Int)] = [(100, true, 3, 112), (100, false, 6, 336), (1000, true, 6, 1008), (1000, false, 62, 31_248),
                                             (1_000_000, true, 16, 1_048_560), (1_000_000, false, 62_499, 31_249_500_000)]
    for (letters, doubling, grows, copied) in expected {
        let sketch = GrowthSketch(letters: letters, doubling: doubling)
        #expect(sketch.grows == grows && sketch.copied == copied, "\(letters) \(doubling)")
        #expect(sketch.capacity >= letters)
    }
}

/// Piece 2's `GapBuffer` starts with 16 slots and doubles: typing into it gives the same copies.
@Test func growthFigureMatchesThePiece() async throws {
    let copied = try await evaluate("""
    const gap = new GapBuffer('');
    const marks = [];
    let size = gap.chars.length, copied = 0;
    for (let n = 1; n <= 1000; n++) {
      gap.insert(n - 1, 'a');
      if (gap.chars.length !== size) { copied += n - 1; size = gap.chars.length; }
      if (n % 100 === 0) marks.push(copied, size);
    }
    return marks;
    """, as: [Int].self)
    let mine = stride(from: 100, through: 1000, by: 100).flatMap { n in
        let sketch = GrowthSketch(letters: n, doubling: true)
        return [sketch.copied, sketch.capacity]
    }
    #expect(copied == mine)
}

@Test func rowSearchFigureFollowsTheReference() async throws {
    let starts = RowSearchSketch.starts
    let text = zip(starts, starts.dropFirst()).map { String(repeating: "a", count: $1 - $0 - 1) + "\n" }.joined() + String(repeating: "a", count: 10)
    #expect(LineIndexSketch(text).starts == starts)
    let rows = try await evaluate("""
    const index = new LineIndex(\(PieceRunner.jsString(text)));
    return Array.from({ length: 201 }, (_, p) => index.rowOf(p));
    """, as: [Int].self)
    for position in 0...200 {
        let search = RowSearchSketch(position)
        #expect(search.row == rows[position], "\(position)")
        #expect(search.turns.count == 4)
        for turn in search.turns { #expect((turn.lo...turn.hi).contains(turn.mid)) }
    }
    #expect(RowSearchSketch(100).turns.map(\.mid) == [8, 12, 10, 9])
}

/// Rounding down, the search that doesn't finish is the one the figure says doesn't finish.
@Test func roundingDownGetsStuck() {
    let stuck = RowSearchSketch(100, roundsUp: false)
    #expect(stuck.row == nil && stuck.turns.last?.lo == stuck.turns.last?.mid)
    for position in 0...200 {
        let search = RowSearchSketch(position, roundsUp: false)
        if let row = search.row { #expect(row == RowSearchSketch(position).row) } else { #expect(search.turns.last!.hi == search.turns.last!.lo + 1) }
    }
}

/// The formulas in `costs` against the reference pieces, on a 10,000-character text: counts the
/// slots each one reads to find the place and writes to make the change.
@Test func costFigureMatchesThePieces() async throws {
    struct Counts: Decodable { let linesFound: Int; let linesMoved: Int; let gapNear: Int; let gapFar: Int; let compared: Int; let shifted: Int; let pieces: [Int] }
    let n = 10_000
    let run = try await evaluate("""
    const line = 'a'.repeat(39), text = Array(250).fill(line).join('\\n') + 'a';
    // Um array que conta que casas foram lidas e escritas.
    const watch = (array) => {
      const read = new Set(), wrote = new Set();
      const proxy = new Proxy(array, {
        get: (t, k) => { if (/^\\d+$/.test(String(k))) read.add(k); return Reflect.get(t, k); },
        set: (t, k, v) => { if (/^\\d+$/.test(String(k))) wrote.add(k); return Reflect.set(t, k, v); },
      });
      return { proxy, read, wrote };
    };
    const lines = new LineBuffer(text);
    let seen = watch(lines.lines); lines.lines = seen.proxy;
    lines.slice(5000, 5001);
    const linesFound = seen.read.size;
    const enter = new LineBuffer(text);
    seen = watch(enter.lines); enter.lines = seen.proxy;
    enter.insert(5000, '\\n');
    const linesMoved = seen.wrote.size;
    const gap = new GapBuffer(text); gap.insert(5000, 'a');
    seen = watch(gap.chars); gap.chars = seen.proxy;
    gap.insert(5001, 'a');
    const gapNear = seen.wrote.size;
    const far = new GapBuffer(text); far.moveGap(0);
    seen = watch(far.chars); far.chars = seen.proxy;
    far.moveGap(text.length);
    const gapFar = seen.read.size;
    const index = new LineIndex(text);
    seen = watch(index.starts); index.starts = seen.proxy;
    index.rowOf(5000);
    const compared = seen.read.size;
    const shift = new LineIndex(text), old = shift.starts.slice();
    shift.insert(5000, 'a');
    const shifted = shift.starts.filter((s, i) => s !== old[i]).length;
    const table = new PieceTable(text), pieces = [];
    for (let k = 0; k < 100; k++) { table.insert(k * 101 + 50, 'b'); pieces.push(table.pieces.length); }
    return { linesFound, linesMoved, gapNear, gapFar, compared, shifted, pieces };
    """, as: Counts.self)
    func near(_ a: Int, _ b: Double, _ what: String) { #expect(abs(Double(a) - b) <= max(b * 0.06, 2), "\(what): \(a) contra \(b)") }
    near(run.linesFound, CostSketch(.lines, .letter, characters: n).find, "achar a linha")
    near(run.linesMoved, CostSketch(.lines, .enter, characters: n).change - 40, "linhas que descem")
    #expect(run.gapNear == Int(CostSketch(.gap, .letter, characters: n).change))
    near(run.gapFar, CostSketch(.gap, .travel, characters: n).change, "viagem do buraco")
    near(run.compared, CostSketch(.index, .letter, characters: n).find, "busca binária")
    near(run.shifted, CostSketch(.index, .letter, characters: n).change, "começos somados")
    // Each edit in a new place adds two pieces, and the next one walks through all that came before it.
    #expect(run.pieces.last == 201)
    let walked = run.pieces.reduce(0) { $0 + $1 - 2 }
    near(walked, CostSketch(.pieces, .everywhere, characters: n).find, "pedaços percorridos")
}

/// The numbers the reading cites, in a 1 MB file.
@Test func costsAreTheNumbersOfTheText() {
    let mega = 1_000_000
    #expect(CostSketch(.string, .everywhere, characters: mega).change == 10_000_000_000)
    #expect(CostSketch(.gap, .everywhere, characters: mega).change == 1_000_000)
    #expect(CostSketch(.pieces, .everywhere, characters: mega).find == 100_000_000)
    #expect(CostSketch(.index, .everywhere, characters: mega).change == 125_000_000)
    #expect(CostSketch(.lines, .letter, characters: mega).find == 12_500)
    #expect(CostSketch(.index, .letter, characters: mega).find == 15)
}

// MARK: - Trees

@Test func pieceTreeFigureFindsTheSamePlaceAsTheList() {
    var tree = PieceTreeSketch()
    #expect(tree.total == .init(letters: 71, breaks: 6))
    #expect(tree.leftOf(3) == .init(letters: 37, breaks: 3) && tree.leftOf(1) == .init(letters: 12, breaks: 1) && tree.leftOf(5) == .init(letters: 9, breaks: 0))
    for position in 0..<71 {
        let path = tree.path(toPosition: position)
        let last = path.last!
        let inList = tree.pieces.indices.last { tree.start($0) <= position }!
        #expect(last.piece == inList && last.step == .inside && path.count <= 3)
        #expect(tree.start(last.piece) + last.looking - tree.leftOf(last.piece).letters == position)
    }
    let breaks = tree.pieces.indices.flatMap { p in tree.pieces[p].breaks.map { (p, tree.start(p) + $0) } }
    for line in 1...6 {
        let last = tree.path(toLine: line).last!
        #expect(last.piece == breaks[line - 1].0)
        let own = tree.pieces[last.piece].breaks[last.looking - tree.leftOf(last.piece).breaks - 1]
        #expect(tree.start(last.piece) + own == breaks[line - 1].1)
    }
    let before = (0..<7).map(tree.leftOf)
    tree.add(2, to: 2)
    #expect((0..<7).filter { tree.leftOf($0) != before[$0] } == [3], "only the root changes")
    #expect(tree.leftOf(3).letters == 39)
    #expect(tree.ancestors(2) == [2, 1, 3])
}

@Test func treeGrowthFigureKeepsOrderAndStaysLow() {
    func order(_ frame: TreeGrowthSketch.Frame) -> [Int] {
        func walk(_ node: Int?) -> [Int] { node.map { walk(frame.nodes[$0].left) + [$0] + walk(frame.nodes[$0].right) } ?? [] }
        return walk(frame.root)
    }
    func size(_ frame: TreeGrowthSketch.Frame, _ node: Int?) -> Int { node.map { 1 + size(frame, frame.nodes[$0].left) + size(frame, frame.nodes[$0].right) } ?? 0 }
    for turning in [false, true] {
        let sketch = TreeGrowthSketch(turning: turning)
        for frame in sketch.frames {
            #expect(order(frame) == Array(frame.nodes.indices))
            for node in frame.nodes { #expect(node.before == size(frame, node.left) * TreeGrowthSketch.letters) }
        }
        #expect(sketch.frames.last?.height == (turning ? 3 : 7))
    }
}

@Test func ropeFigureSharesFourOfSevenNodes() {
    let rope = RopeSketch(changing: 1)
    #expect(rope.text(from: RopeSketch.before) == "um dois tres quatro")
    #expect(rope.text(from: RopeSketch.after) == "um dois e meio tres quatro")
    #expect(rope.parts[RopeSketch.after] == .branch(left: 8, right: 5, weight: 15))
    for leaf in 0..<4 {
        let rope = RopeSketch(changing: leaf)
        let old = rope.reached(from: RopeSketch.before), new = rope.reached(from: RopeSketch.after)
        #expect(old.count == 7 && new.count == 7 && old.intersection(new).count == 4)
        #expect(rope.text(from: RopeSketch.before) == "um dois tres quatro", "the earlier version does not change")
        for case .branch(let left, _, let weight) in rope.parts { #expect(rope.text(from: left).count == weight) }
        #expect(rope.text(from: RopeSketch.after).count == 19 + 7)
    }
}
