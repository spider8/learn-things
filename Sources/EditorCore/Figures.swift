/// The figures of the chapters and statements. In Markdown, each one is a ```` ```figure <id> ````
/// block with the caption inside; the drawing lives in EditorUI.
public enum EditorFigure: String, CaseIterable, Sendable {
    case bytes, openText = "open-text", bufferContract = "buffer-contract"
    case lineArray = "line-array", gapBuffer = "gap-buffer", pieceTable = "piece-table", lineIndex = "line-index", costs
    case editorLoop = "editor-loop", editorState = "editor-state", kiloLoop = "kilo-loop", cursorModes = "cursor-modes"
    case commandSentence = "command-sentence", verbNoun = "verb-noun", commandPipeline = "command-pipeline"
    case rangeKinds = "range-kinds", rangeExceptions = "range-exceptions", registerPut = "register-put", cursorLanding = "cursor-landing"
    case changeRecorder = "change-recorder", undoDot = "undo-dot"
    case commandGrammar = "command-grammar", commandWords = "command-words"
}

public struct TextPos: Equatable, Sendable {
    public let row: Int
    public let col: Int

    public init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }
}

/// A span of text: characters, with the end excluded, or whole lines.
public enum TextSpan: Equatable, Sendable {
    case chars(TextPos, TextPos)
    case lines(Int, Int)

    public var isLines: Bool {
        if case .lines = self { true } else { false }
    }

    public func contains(row: Int, col: Int) -> Bool {
        switch self {
        case .lines(let first, let last): row >= first && row <= last
        case .chars(let a, let b): (row, col) >= (a.row, a.col) && (row, col) < (b.row, b.col)
        }
    }
}

/// A command run on a small text, with everything a figure shows of it. The tests run each one in
/// the reference editor and compare.
public struct EditExample: Equatable, Sendable {
    public let keys: String
    public let before: [String]
    public let cursor: TextPos
    public let after: [String]
    public let landing: TextPos
    /// What the operator took, in `before`.
    public let taken: TextSpan?
    /// What the paste put in, in `after`.
    public let added: TextSpan?
    public let register: String
    /// Whether the command ends in Insert mode.
    public let inserting: Bool

    init(_ keys: String, _ before: [String], _ cursor: TextPos, to after: [String], _ landing: TextPos,
         taken: TextSpan? = nil, added: TextSpan? = nil, register: String = "", inserting: Bool = false) {
        self.keys = keys
        self.before = before
        self.cursor = cursor
        self.after = after
        self.landing = landing
        self.taken = taken
        self.added = added
        self.register = register
        self.inserting = inserting
    }
}

extension EditExample {
    private static let text = ["um dois tres", "mais uma", "fim"]

    public static let dw = EditExample("dw", text, .init(0, 3), to: ["um tres", "mais uma", "fim"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 8)), register: "dois ")
    public static let de = EditExample("de", text, .init(0, 3), to: ["um  tres", "mais uma", "fim"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let dj = EditExample("dj", text, .init(0, 3), to: ["fim"], .init(0, 0),
                                       taken: .lines(0, 1), register: "um dois tres\nmais uma\n")
    public static let dft = EditExample("dft", text, .init(0, 3), to: ["um res", "mais uma", "fim"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 9)), register: "dois t")
    public static let diw = EditExample("diw", text, .init(0, 3), to: ["um  tres", "mais uma", "fim"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")

    // Vim's exceptions.
    public static let cw = EditExample("cw", ["um dois tres"], .init(0, 3), to: ["um  tres"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 7)), register: "dois", inserting: true)
    public static let dwAtLineEnd = EditExample("dw", ["um dois", "tres"], .init(0, 3), to: ["um ", "tres"], .init(0, 2),
                                                taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let dbAtLineStart = EditExample("db", ["um dois", "tres"], .init(1, 0), to: ["um ", "tres"], .init(0, 2),
                                                  taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let d3w = EditExample("d3w", ["  um dois", "tres", "fim"], .init(0, 2), to: ["fim"], .init(0, 0),
                                        taken: .lines(0, 1), register: "  um dois\ntres\n")
    public static let dh = EditExample("dh", ["um"], .init(0, 0), to: ["um"], .init(0, 0))
    public static let dl = EditExample("dl", ["um"], .init(0, 1), to: ["u"], .init(0, 0),
                                       taken: .chars(.init(0, 1), .init(0, 2)), register: "m")

    // The register and the paste.
    public static let yyp = EditExample("yyp", ["um", "dois"], .init(0, 1), to: ["um", "um", "dois"], .init(1, 0),
                                        taken: .lines(0, 0), added: .lines(1, 1), register: "um\n")
    public static let ywp = EditExample("ywp", ["um dois"], .init(0, 0), to: ["uum m dois"], .init(0, 3),
                                        taken: .chars(.init(0, 0), .init(0, 3)), added: .chars(.init(0, 1), .init(0, 4)), register: "um ")

    // Where the cursor lands.
    public static let dd = EditExample("dd", ["um", "  dois"], .init(0, 0), to: ["  dois"], .init(0, 2),
                                       taken: .lines(0, 0), register: "um\n")
    public static let yiw = EditExample("yiw", ["um dois"], .init(0, 5), to: ["um dois"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let yy = EditExample("yy", ["um dois"], .init(0, 5), to: ["um dois"], .init(0, 5),
                                       taken: .lines(0, 0), register: "um dois\n")
    public static let y2wp = EditExample("y2wp", ["um dois", "tres"], .init(0, 3), to: ["um ddois", "tresois", "tres"], .init(0, 4),
                                         taken: .chars(.init(0, 3), .init(1, 4)), added: .chars(.init(0, 4), .init(1, 4)), register: "dois\ntres")
    public static let yypIndented = EditExample("yyp", ["um", "  dois"], .init(1, 4), to: ["um", "  dois", "  dois"], .init(2, 2),
                                                taken: .lines(1, 1), added: .lines(2, 2), register: "  dois\n")

    // The editor's loop, one key per turn.
    public static let l = EditExample("l", ["um dois"], .init(0, 0), to: ["um dois"], .init(0, 1))
    public static let x = EditExample("x", ["um dois"], .init(0, 1), to: ["u dois"], .init(0, 1),
                                      taken: .chars(.init(0, 1), .init(0, 2)), register: "m")

    /// `cwazul<Esc>`, one more key each time.
    public static let recorded: [EditExample] = [
        ("cw", "cor = ", 6), ("cwa", "cor = a", 7), ("cwaz", "cor = az", 8), ("cwazu", "cor = azu", 9),
        ("cwazul", "cor = azul", 10), ("cwazul<Esc>", "cor = azul", 9),
    ].map { keys, line, col in
        EditExample(keys, ["cor = verde"], .init(0, 6), to: [line], .init(0, col),
                    taken: .chars(.init(0, 6), .init(0, 11)), register: "verde", inserting: !keys.hasSuffix("<Esc>"))
    }

    public static let all: [EditExample] = [
        dw, de, dj, dft, diw, cw, dwAtLineEnd, dbAtLineStart, d3w, dh, dl, yyp, ywp, dd, yiw, yy, y2wp, yypIndented, l, x,
    ] + recorded + RangeExample.all.map(\.edit)
}

/// The figure's gap buffer: cells with identity, so the drawing knows which character moved.
public struct GapSketch: Sendable {
    public struct Cell: Identifiable, Equatable, Sendable {
        public let id: Int
        public let char: Character?
    }

    public private(set) var cells: [Cell]
    public private(set) var gapStart: Int
    public private(set) var gapEnd: Int
    /// The cells of the characters the last action copied from one place in the array to another.
    public private(set) var moved: Set<Int> = []
    /// How many characters all the actions have copied so far.
    public private(set) var total = 0
    private var nextID: Int

    public init(before: String, gap: Int, after: String) {
        let chars = before.map(Optional.some) + Array(repeating: nil, count: gap) + after.map(Optional.some)
        cells = chars.enumerated().map { Cell(id: $0.offset, char: $0.element) }
        gapStart = before.count
        gapEnd = before.count + gap
        nextID = chars.count
    }

    public var text: String { String(cells.compactMap(\.char)) }
    public var copied: Int { moved.count }
    public var isFull: Bool { gapStart == gapEnd }

    /// As in the piece's `insert`: a full gap doubles the array, and that copies the whole text.
    public mutating func type(_ char: Character) {
        moved = []
        if isFull {
            moved = Set(cells.map(\.id))
            let extra = cells.count
            cells.insert(contentsOf: (0..<extra).map { Cell(id: nextID + $0, char: nil) }, at: gapEnd)
            nextID += extra
            gapEnd += extra
        }
        total += copied
        cells[gapStart] = Cell(id: cells[gapStart].id, char: char)
        gapStart += 1
    }

    /// Erases the character before the gap: its slot now belongs to the gap, and nothing moves.
    public mutating func erase() {
        guard gapStart > 0 else { return }
        moved = []
        gapStart -= 1
        cells[gapStart] = Cell(id: cells[gapStart].id, char: nil)
    }

    /// Takes the gap to position `target` of the text.
    public mutating func move(to target: Int) {
        moved = []
        while gapStart > target {
            moved.insert(cells[gapStart - 1].id)
            cells.insert(cells.remove(at: gapStart - 1), at: gapEnd - 1)
            gapStart -= 1
            gapEnd -= 1
        }
        while gapStart < target {
            moved.insert(cells[gapEnd].id)
            cells.insert(cells.remove(at: gapEnd), at: gapStart)
            gapStart += 1
            gapEnd += 1
        }
        total += copied
    }
}

/// The figure's piece table: the two strings, the list of pieces and what the last edit did to it.
public struct PieceSketch: Equatable, Sendable {
    public struct Piece: Identifiable, Equatable, Sendable {
        /// The piece that grows or loses an end stays the same one; one born of a cut is another.
        public let id: Int
        public let added: Bool
        public let start: Int
        public let end: Int
        public var length: Int { end - start }
    }

    public enum Outcome: Equatable, Sendable {
        case opened
        /// The insertion fell in the middle of a piece, on a boundary, or where the last typed text ended.
        case split, border, grew
        /// How many pieces the removal cut and how many it took out of the list.
        case removed(cut: Int, gone: Int)
    }

    public static let original = "um dois tres"
    public private(set) var added = ""
    public private(set) var pieces = [Piece(id: 0, added: false, start: 0, end: 12)]
    public private(set) var outcome = Outcome.opened
    private var nextID = 1

    public init() {}

    public func text(of piece: Piece) -> String {
        String(Array(piece.added ? added : Self.original)[piece.start..<piece.end])
    }

    public var text: String { pieces.map(text(of:)).joined() }
    public var length: Int { pieces.reduce(0) { $0 + $1.length } }

    private mutating func piece(_ added: Bool, _ start: Int, _ end: Int) -> Piece {
        defer { nextID += 1 }
        return Piece(id: nextID, added: added, start: start, end: end)
    }

    public mutating func insert(_ at: Int, _ text: String) {
        let start = added.count
        added += text
        var index = 0, inside = at
        while index < pieces.count, inside > pieces[index].length {
            inside -= pieces[index].length
            index += 1
        }
        let fresh = piece(true, start, start + text.count)
        guard index < pieces.count else {
            pieces.append(fresh)
            return outcome = .border
        }
        let old = pieces[index]
        if inside == 0 {
            pieces.insert(fresh, at: index)
            outcome = .border
        } else if inside < old.length {
            pieces.replaceSubrange(index...index, with: [
                Piece(id: old.id, added: old.added, start: old.start, end: old.start + inside), fresh, piece(old.added, old.start + inside, old.end),
            ])
            outcome = .split
        } else if old.added, old.end == start {
            pieces[index] = Piece(id: old.id, added: true, start: old.start, end: old.end + text.count)
            outcome = .grew
        } else {
            pieces.insert(fresh, at: index + 1)
            outcome = .border
        }
    }

    public mutating func delete(_ from: Int, _ to: Int) {
        var kept: [Piece] = [], position = 0, cut = 0, gone = 0
        for old in pieces {
            let a = position, b = position + old.length
            position = b
            guard b > from, a < to else {
                kept.append(old)
                continue
            }
            if a < from { kept.append(Piece(id: old.id, added: old.added, start: old.start, end: old.start + from - a)) }
            if b > to {
                let start = old.start + to - a
                kept.append(a < from ? piece(old.added, start, old.end) : Piece(id: old.id, added: old.added, start: start, end: old.end))
            }
            if a >= from, b <= to { gone += 1 } else { cut += 1 }
        }
        pieces = kept
        outcome = .removed(cut: cut, gone: gone)
    }

    /// The four moments the figure keeps as shortcuts: open, insert in the middle, type right after, erase.
    public static let moments: [PieceSketch] = {
        var sketch = PieceSketch(), all = [sketch]
        sketch.insert(2, " e"); all.append(sketch)
        sketch.insert(4, " mais"); all.append(sketch)
        sketch.delete(10, 15); all.append(sketch)
        return all
    }()
}

/// The figure's line index: where each line starts.
public struct LineIndexSketch: Sendable {
    public static let example = "um\ndois\ntres"

    public let text: String
    public let starts: [Int]

    public init(_ text: String) {
        self.text = text
        starts = [0] + text.enumerated().filter { $0.element == "\n" }.map { $0.offset + 1 }
    }

    /// The line of a position: the last start that doesn't go past it.
    public func row(of position: Int) -> Int {
        var low = 0, high = starts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= position { low = middle } else { high = middle - 1 }
        }
        return low
    }
}

/// An edit seen by the line index: which starts stay, which are added to, which disappear and which are born.
public struct LineIndexEdit: Sendable {
    public struct Start: Equatable, Sendable {
        /// - shifted: how much the edit added. - gone: the line lost the break that came before. -
        ///   born: came from a new break.
        public enum Fate: Equatable, Sendable { case kept, shifted(Int), gone, born }
        public let value: Int
        public let fate: Fate

        public init(value: Int, fate: Fate) {
            self.value = value
            self.fate = fate
        }
    }

    public let before: LineIndexSketch
    public let after: LineIndexSketch
    /// The starts from before, with what happens to each one, and those from after, with what brought them.
    public let old: [Start]
    public let new: [Start]

    public init(_ text: String, insert added: String, at position: Int) {
        let chars = Array(text)
        before = LineIndexSketch(text)
        after = LineIndexSketch(String(chars[..<position]) + added + String(chars[position...]))
        let row = before.row(of: position)
        func fate(_ line: Int) -> Start.Fate { line <= row ? .kept : .shifted(added.count) }
        old = before.starts.enumerated().map { Start(value: $0.element, fate: fate($0.offset)) }
        let born = added.enumerated().filter { $0.element == "\n" }.map { Start(value: position + $0.offset + 1, fate: .born) }
        let kept = before.starts.enumerated().map { line, start in Start(value: line <= row ? start : start + added.count, fate: fate(line)) }
        new = Array(kept[...row]) + born + Array(kept[(row + 1)...])
    }

    public init(_ text: String, deleteFrom from: Int, to: Int) {
        let chars = Array(text)
        before = LineIndexSketch(text)
        after = LineIndexSketch(String(chars[..<from]) + String(chars[to...]))
        old = before.starts.map { Start(value: $0, fate: $0 <= from ? .kept : $0 <= to ? .gone : .shifted(from - to)) }
        new = old.filter { $0.fate != .gone }.map { start in
            if case .shifted(let by) = start.fate { Start(value: start.value + by, fate: start.fate) } else { start }
        }
    }
}
