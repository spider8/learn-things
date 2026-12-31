// What the screen and mode figures show: a toy editor with the keys they use, the window, the tabs,
// what needs repainting and the states. The tests compare it with the engine.

/// A small editor: the lines, the cursor with the desired column, and the window.
public struct MiniEditor: Equatable, Sendable {
    /// A column past all of them, the `want` that `$` leaves.
    public static let endOfLine = Int.max

    public private(set) var lines: [String]
    public private(set) var cursor: TextPos
    public private(set) var want: Int
    public private(set) var top = 0
    public let height: Int

    public init(_ lines: [String], cursor: TextPos = TextPos(0, 0), height: Int) {
        self.lines = lines
        self.cursor = cursor
        self.height = height
        want = cursor.col
        scroll()
    }

    /// What the window shows, with `~` past the end.
    public var rows: [String] { (top..<top + height).map { $0 < lines.count ? lines[$0] : "~" } }

    public mutating func press(_ key: String) {
        let last = lines[cursor.row].count - 1
        switch key {
        // A step that doesn't move fails, and the desired column stays.
        case "h": if cursor.col > 0 { place(cursor.row, cursor.col - 1) }
        case "l": if cursor.col < last { place(cursor.row, cursor.col + 1) }
        case "0": place(cursor.row, 0)
        case "$":
            place(cursor.row, max(last, 0))
            want = Self.endOfLine
        case "j", "k":
            let row = cursor.row + (key == "j" ? 1 : -1)
            guard lines.indices.contains(row) else { return }
            cursor = TextPos(row, max(min(want, lines[row].count - 1), 0))
        case "gg": place(0, 0)
        case "G": place(lines.count - 1, 0)
        case "x":
            guard last >= 0 else { return }
            var chars = Array(lines[cursor.row])
            chars.remove(at: cursor.col)
            lines[cursor.row] = String(chars)
            place(cursor.row, max(min(cursor.col, chars.count - 1), 0))
        case "dd":
            lines.remove(at: cursor.row)
            if lines.isEmpty { lines = [""] }
            place(min(cursor.row, lines.count - 1), 0)
        default: return
        }
        scroll()
    }

    /// Puts the cursor at the start of a line, like a click.
    public mutating func jump(to row: Int) {
        place(row, 0)
        scroll()
    }

    private mutating func place(_ row: Int, _ col: Int) {
        cursor = TextPos(row, col)
        want = col
    }

    /// Only what the cursor needs.
    private mutating func scroll() {
        if cursor.row < top { top = cursor.row }
        if cursor.row >= top + height { top = cursor.row - height + 1 }
    }
}

/// What is left to write for the screen that is there to become the one that should be.
public struct RepaintSketch: Equatable, Sendable {
    /// The screen lines that differ, written one by one.
    public let changed: [Int]
    /// With a terminal that can scroll: which band it pushes, how many lines up, and the missing ones.
    public let scrolled: (region: ClosedRange<Int>, by: Int)?
    public let written: [Int]

    public init(from old: [String], to new: [String]) {
        let changed = new.indices.filter { old[$0] != new[$0] }
        var best = changed, move: (region: ClosedRange<Int>, by: Int)?
        for first in new.indices {
            for by in (1 - new.count)..<new.count where by != 0 {
                let left = new.indices.filter { row in
                    guard row >= first else { return old[row] != new[row] }
                    let source = row + by
                    return source < first || source >= old.count || old[source] != new[row]
                }
                if left.count < best.count {
                    best = left
                    move = (first...(new.count - 1), by)
                }
            }
        }
        self.changed = changed
        written = best
        scrolled = move
    }

    public static func == (a: Self, b: Self) -> Bool {
        a.changed == b.changed && a.written == b.written && a.scrolled?.region == b.scrolled?.region && a.scrolled?.by == b.scrolled?.by
    }
}

/// A line with tabs, with the screen column of each character.
public struct TabSketch: Equatable, Sendable {
    public static let stop = 4

    public struct Cell: Equatable, Sendable {
        public let char: Character
        public let column: Int
        public let width: Int
    }

    public let cells: [Cell]
    /// The screen column right after the last character.
    public let end: Int

    /// The figure's line: some letters, a tab, `b`, another tab and `c`.
    public static func line(letters: Int) -> String { String(repeating: "a", count: letters) + "\tb\tc" }

    public init(_ line: String) {
        var x = 0
        cells = line.map { char in
            let width = char == "\t" ? Self.stop - x % Self.stop : 1
            defer { x += width }
            return Cell(char: char, column: x, width: width)
        }
        end = x
    }
}

/// The editor seen as a state machine: what a key does depends on the state it lands in.
public struct ModeSketch: Equatable, Sendable {
    public enum State: CaseIterable, Sendable { case normal, waiting, insert, command }

    /// What the key means in the current state.
    public enum Meaning: Equatable, Sendable {
        case startDelete, startChange, wholeLine, nextWord, inside, around, theWord
        case insertBefore, insertAfter, deleteLetter, commandLine, letter, run, back, nothing
    }

    public static let keys = ["d", "c", "w", "i", "a", "x", ":", "<CR>", "<Esc>"]

    public private(set) var state = State.normal
    public private(set) var pending = ""
    /// What has been typed on the command line so far.
    public private(set) var typed = ""
    public private(set) var line = Array("cor = verde")
    public private(set) var column = 6
    public private(set) var last: (key: String, meaning: Meaning, from: State)?

    public init() {}

    public static func == (a: Self, b: Self) -> Bool {
        a.state == b.state && a.pending == b.pending && a.typed == b.typed && a.line == b.line && a.column == b.column
    }

    public func meaning(_ key: String) -> Meaning {
        if key == "<Esc>" { return .back }
        switch state {
        case .insert: return key == "<CR>" ? .nothing : .letter
        case .command: return key == "<CR>" ? .run : .letter
        case .waiting:
            if pending.count == 2 { return key == "w" ? .theWord : .nothing }
            return key == pending ? .wholeLine : ["w": .nextWord, "i": .inside, "a": .around][key] ?? .nothing
        case .normal:
            return ["d": .startDelete, "c": .startChange, "w": .nextWord, "i": .insertBefore, "a": .insertAfter, "x": .deleteLetter, ":": .commandLine][key] ?? .nothing
        }
    }

    public mutating func press(_ key: String) {
        let meaning = meaning(key), from = state
        defer { last = (key, meaning, from) }
        switch meaning {
        case .back:
            if state == .insert { column = max(column - 1, 0) }
            rest()
        case .letter:
            if state == .insert {
                line.insert(Character(key), at: column)
                column += 1
            } else {
                typed += key
            }
        case .run: rest()
        case .commandLine: state = .command
        case .insertBefore: state = .insert
        case .insertAfter:
            column = min(column + 1, line.count)
            state = .insert
        case .deleteLetter:
            if column < line.count { line.remove(at: column) }
            column = min(column, max(line.count - 1, 0))
        case .startDelete, .startChange, .inside, .around:
            pending += key
            state = .waiting
        case .nextWord where from == .normal: column = min(nextWord(), max(line.count - 1, 0))
        case .nextWord: apply(pending == "c" && column < line.count && kind(column) != 0 ? column..<run(column).upperBound : column..<nextWord())
        case .wholeLine: apply(0..<line.count)
        case .theWord: apply(object(around: pending.hasSuffix("a")))
        // A key that doesn't continue the command cancels it.
        case .nothing: if state == .waiting { rest() }
        }
    }

    private mutating func rest() {
        state = .normal
        pending = ""
        typed = ""
    }

    private mutating func apply(_ range: Range<Int>) {
        let changes = pending.hasPrefix("c")
        line.removeSubrange(range)
        rest()
        state = changes ? .insert : .normal
        column = changes ? range.lowerBound : min(range.lowerBound, max(line.count - 1, 0))
    }

    /// 0 blank, 1 punctuation, 2 letter, as in the `charClass` of piece 9.
    private func kind(_ i: Int) -> Int { line[i] == " " ? 0 : line[i].isLetter ? 2 : 1 }

    private func run(_ i: Int) -> Range<Int> {
        var low = i, high = i + 1
        while low > 0, kind(low - 1) == kind(i) { low -= 1 }
        while high < line.count, kind(high) == kind(i) { high += 1 }
        return low..<high
    }

    private func nextWord() -> Int {
        guard column < line.count else { return column }
        var i = run(column).upperBound
        while i < line.count, kind(i) == 0 { i += 1 }
        return i
    }

    private func object(around: Bool) -> Range<Int> {
        guard column < line.count else { return column..<column }
        let word = run(column)
        guard around else { return word }
        if word.upperBound < line.count, kind(column) == 0 || kind(word.upperBound) == 0 { return word.lowerBound..<run(word.upperBound).upperBound }
        // With no space after, `aw` takes the one before, except the line's indentation.
        guard word.lowerBound > 0, kind(word.lowerBound - 1) == 0, run(word.lowerBound - 1).lowerBound > 0 else { return word }
        return run(word.lowerBound - 1).lowerBound..<word.upperBound
    }
}

/// The six keys that enter Insert mode, on the line `··dois` with the cursor on the `o`.
public struct InsertEntry: Equatable, Sendable {
    public static let line = "  dois"
    public static let cursor = 3

    public let key: String
    /// The text after the key, the line and column where typing starts, and the column after `<Esc>`.
    public let lines: [String]
    public let row: Int
    public let column: Int
    public let afterEscape: Int

    public static let all = [
        InsertEntry(key: "i", lines: [line], row: 0, column: 3, afterEscape: 2),
        InsertEntry(key: "a", lines: [line], row: 0, column: 4, afterEscape: 3),
        InsertEntry(key: "I", lines: [line], row: 0, column: 2, afterEscape: 1),
        InsertEntry(key: "A", lines: [line], row: 0, column: 6, afterEscape: 5),
        InsertEntry(key: "o", lines: [line, ""], row: 1, column: 0, afterEscape: 0),
        InsertEntry(key: "O", lines: ["", line], row: 0, column: 0, afterEscape: 0),
    ]
}

/// The time to send letters over a modem: ten bits per letter, with the start and stop ones.
public enum ModemSketch {
    public static let columns = 80, rows = 24
    public static let speeds = [300, 1200, 9600]

    public static func seconds(letters: Int, baud: Int) -> Double { Double(letters) * 10 / Double(baud) }
}

/// The whole state of the editor after each key of `f:wcwazul<Esc>u<C-r>`, on `cor: verde↵fim`.
public struct EditorMoment: Equatable, Sendable {
    public var key = ""
    public var line = "cor: verde"
    public var column = 0
    public var want = 0
    public var inserting = false
    public var pending = ""
    public var register = ""
    public var search = ""
    public var change = ""
    public var undo = 0
    public var redo = 0

    public static let second = "fim"

    public static let tape: [EditorMoment] = {
        var now = EditorMoment()
        let typing = zip(["a", "z", "u", "l"], 1...).map { key, count in
            (key, { (now: inout EditorMoment) in
                now.line += key
                now.column = 5 + count
            })
        }
        let keys: [(String, (inout EditorMoment) -> Void)] = [
            ("f", { $0.pending = "f" }),
            (":", { ($0.pending, $0.search, $0.column, $0.want) = ("", "f:", 3, 3) }),
            ("w", { ($0.column, $0.want) = (5, 5) }),
            ("c", { $0.pending = "c" }),
            ("w", { ($0.pending, $0.line, $0.inserting, $0.register) = ("", "cor: ", true, "verde") }),
        ] + typing + [
            ("<Esc>", { ($0.inserting, $0.column, $0.want, $0.change, $0.undo) = (false, 8, 8, "cwazul<Esc>", 1) }),
            ("u", { ($0.line, $0.column, $0.want, $0.undo, $0.redo) = ("cor: verde", 5, 5, 0, 1) }),
            ("<C-r>", { ($0.line, $0.undo, $0.redo) = ("cor: azul", 1, 0) }),
        ]
        return [now] + keys.map { key, change in
            now.key = key
            change(&now)
            return now
        }
    }()
}

/// What the Control key does to a letter's code: it clears the top two of the seven bits.
public struct ControlSketch: Equatable, Sendable {
    public let letter: Character
    public let code: UInt8
    public var sent: UInt8 { code & 0b001_1111 }

    /// The figure's letters and the key that sends the same byte, when there is one.
    public static let all: [(letter: Character, twin: String?)] = [("[", "Esc"), ("M", "Return"), ("I", "Tab"), ("H", "Backspace"), ("R", nil)]

    public init(_ letter: Character) {
        self.letter = letter
        code = letter.asciiValue ?? 0
    }

    public static func bits(_ byte: UInt8) -> [Bool] { (0..<7).reversed().map { byte >> $0 & 1 == 1 } }
}
