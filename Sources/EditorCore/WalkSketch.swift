/// The character classes of piece 9.
public enum CharClass: Int, Sendable {
    case blank, punctuation, word

    /// - big: the WORDS of `W`, in which there are only blanks and the rest.
    public init(_ char: Character?, big: Bool) {
        guard let char, char != " ", char != "\t" else { self = .blank; return }
        guard !big, let code = char.utf16.first else { self = .punctuation; return }
        let letter = (48...57).contains(code) || (65...90).contains(code) || (97...122).contains(code) || code == 95 || code >= 0xC0
        self = letter ? .word : .punctuation
    }
}

/// The kernel's `Walker` in Swift, so the figures can walk without the engine. It keeps where it has been.
public struct TextWalker: Equatable, Sendable {
    /// Why the walk took a step: it's what the figure paints.
    public enum Phase: Sendable { case first, run, blanks, back }

    public struct Visit: Equatable, Sendable {
        public let at: TextPos
        public let phase: Phase
    }

    public let lines: [[Character]]
    public private(set) var at: TextPos
    public private(set) var trail: [Visit] = []

    public init(_ lines: [String], at: TextPos) {
        self.lines = lines.map(Array.init)
        self.at = at
    }

    /// The character at the place, or nil at the end of the line.
    public var char: Character? { at.col < lines[at.row].count ? lines[at.row][at.col] : nil }
    public var onEmptyLine: Bool { lines[at.row].isEmpty }

    /// 0 moved along the line, 2 landed at its end, 1 went on to the next one, -1 there was nowhere to go.
    @discardableResult public mutating func inc(_ phase: Phase = .first) -> Int {
        let length = lines[at.row].count
        if at.col < length {
            move(to: TextPos(at.row, at.col + 1), phase)
            return at.col < length ? 0 : 2
        }
        guard at.row + 1 < lines.count else { return -1 }
        move(to: TextPos(at.row + 1, 0), phase)
        return 1
    }

    /// 0 moved back along the line, 1 went up to the end of the one above, -1 was already at the start.
    @discardableResult public mutating func dec(_ phase: Phase = .first) -> Int {
        if at.col > 0 {
            move(to: TextPos(at.row, at.col - 1), phase)
            return 0
        }
        guard at.row > 0 else { return -1 }
        move(to: TextPos(at.row - 1, lines[at.row - 1].count), phase)
        return 1
    }

    private mutating func move(to target: TextPos, _ phase: Phase) {
        at = target
        trail.append(Visit(at: target, phase: phase))
    }
}

/// A Normal mode word motion, with the path it took.
public struct WordWalk: Equatable, Sendable {
    public static let keys = ["w", "b", "e", "ge"]
    public static let bigKeys = ["W", "B", "E", "gE"]

    public let key: String
    public let from: TextPos
    /// Where the cursor ends up.
    public let to: TextPos
    public let trail: [TextWalker.Visit]
    /// False when there was nowhere to go: the editor beeps.
    public let ok: Bool

    public init(_ key: String, in lines: [String], from: TextPos) {
        self.key = key
        self.from = from
        var walker = TextWalker(lines, at: from)
        let big = Self.bigKeys.contains(key)
        ok = switch key.lowercased() {
        case "w": walker.toNextStart(big)
        case "b": walker.toStartBehind(big)
        case "e": walker.toNextEnd(big)
        default: walker.toEndBehind(big)
        }
        trail = walker.trail
        // The Normal mode cursor doesn't sit past the last character.
        to = TextPos(walker.at.row, min(walker.at.col, max(walker.lines[walker.at.row].count - 1, 0)))
    }
}

private extension TextWalker {
    func isClass(_ other: CharClass, _ big: Bool) -> Bool { CharClass(char, big: big) == other }

    /// The `forwardWord` of piece 9.
    mutating func toNextStart(_ big: Bool) -> Bool {
        let start = CharClass(char, big: big), last = at.row == lines.count - 1
        let first = inc(start == .blank ? .blanks : .run)
        if first == -1 || (first >= 1 && last) { return false }
        if start != .blank {
            while isClass(start, big) { if inc(.run) == -1 { return true } }
        }
        while isClass(.blank, big) {
            if onEmptyLine { break }
            if inc(.blanks) == -1 { return true }
        }
        return true
    }

    /// The `backWord`.
    mutating func toStartBehind(_ big: Bool) -> Bool {
        if dec() == -1 { return false }
        while isClass(.blank, big) {
            if onEmptyLine { return true }
            if dec(.blanks) == -1 { return true }
        }
        let run = CharClass(char, big: big)
        while isClass(run, big) { if dec(.run) == -1 { return true } }
        inc(.back)
        return true
    }

    /// The `endWord`.
    mutating func toNextEnd(_ big: Bool) -> Bool {
        let start = CharClass(char, big: big)
        if inc() == -1 { return false }
        if start == .blank || !isClass(start, big) {
            while isClass(.blank, big) { if inc(.blanks) == -1 { return false } }
        }
        let run = CharClass(char, big: big)
        while isClass(run, big) { if inc(.run) == -1 { return false } }
        dec(.back)
        return true
    }

    /// The `backEndWord`.
    mutating func toEndBehind(_ big: Bool) -> Bool {
        let start = CharClass(char, big: big)
        if dec(start == .blank ? .blanks : .run) == -1 { return false }
        if start != .blank {
            while isClass(start, big) { if dec(.run) == -1 { return true } }
        }
        while isClass(.blank, big) {
            if onEmptyLine { break }
            if dec(.blanks) == -1 { return true }
        }
        return true
    }
}

/// `%` walking from a parenthesis to its match, with how many are open at each step.
public struct BracketWalk: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let col: Int
        /// How many parentheses are open after reading this character, counting the starting one.
        public let open: Int
    }

    public let line: [Character]
    public let start: Int
    public let steps: [Step]
    /// The match, if the count got back to zero.
    public let pair: Int?
    public var forward: Bool { line[start] == "(" }

    public init(_ line: String, from start: Int) {
        let chars = Array(line)
        let forward = chars[start] == "("
        var col = start, open = 0, steps: [Step] = [], pair: Int?
        while chars.indices.contains(col) {
            if chars[col] == chars[start] { open += 1 } else if chars[col] == (forward ? ")" : "(") { open -= 1 }
            steps.append(Step(col: col, open: open))
            if open == 0 { pair = col; break }
            col += forward ? 1 : -1
        }
        self.line = chars
        self.start = start
        self.steps = steps
        self.pair = pair
    }

    public static let nested = "f(a, (b), c)"
    public static let quoted = "f(\")\", x)"
    /// Where Vim's `%` goes in `quoted`, which it reads knowing about the quotes.
    public static let vimPairInQuoted = [1: 8, 8: 1]
}

/// A text object on a single line, with count 1 and no backslash: the two ends, found from the
/// cursor.
public struct ObjectSketch: Equatable, Sendable {
    public static let keys = ["iw", "aw", "i\"", "a\"", "i(", "a("]
    public static let samples = ["soma(a, \"um dois\") + 1", "f(a, (b), c)", "x = \"a\" + \"b\""]

    public let line: [Character]
    public let cursor: Int
    /// Nil when there is no object. The end is excluded.
    public let range: Range<Int>?
    /// The cursor hasn't reached the opening quote or parenthesis yet. The range of `a"` doesn't
    /// tell: it can start in the preceding blanks, where the cursor is.
    public let isAhead: Bool

    public init(_ key: String, in line: String, cursor: Int) {
        let chars = Array(line)
        let around = key.first == "a"
        self.line = chars
        self.cursor = cursor
        let range = switch key.last {
        case "w": Self.word(chars, cursor, around: around)
        case "\"": Self.quotes(chars, cursor, around: around)
        default: Self.brackets(chars, cursor, around: around)
        }
        self.range = range
        let mark: Character? = key.last == "w" ? nil : key.last
        isAhead = range.flatMap { found in chars.indices.first { $0 >= found.lowerBound - (around ? 0 : 1) && chars[$0] == mark } }.map { cursor < $0 } ?? false
    }

    private static func run(_ line: [Character], at col: Int) -> Range<Int> {
        let kind = CharClass(line[col], big: false)
        let same = { (i: Int) in CharClass(line[i], big: false) == kind }
        var low = col, high = col + 1
        while low > 0, same(low - 1) { low -= 1 }
        while high < line.count, same(high) { high += 1 }
        return low..<high
    }

    private static func isBlank(_ line: [Character], _ col: Int) -> Bool {
        line.indices.contains(col) && CharClass(line[col], big: false) == .blank
    }

    private static func word(_ line: [Character], _ cursor: Int, around: Bool) -> Range<Int>? {
        let run = run(line, at: cursor)
        guard around else { return run }
        if isBlank(line, cursor) {
            return run.upperBound < line.count ? run.lowerBound..<self.run(line, at: run.upperBound).upperBound : nil
        }
        if isBlank(line, run.upperBound) { return run.lowerBound..<self.run(line, at: run.upperBound).upperBound }
        // With no blanks after, the ones before; never the line's indentation.
        guard isBlank(line, run.lowerBound - 1) else { return run }
        let before = self.run(line, at: run.lowerBound - 1)
        return before.lowerBound > 0 ? before.lowerBound..<run.upperBound : run
    }

    private static func quotes(_ line: [Character], _ cursor: Int, around: Bool) -> Range<Int>? {
        let marks = line.indices.filter { line[$0] == "\"" }
        let open: Int, close: Int
        if let index = marks.firstIndex(of: cursor) {
            // On top of a quote, the pairs from the start of the line tell whether it opens or closes.
            let first = index - index % 2
            guard first + 1 < marks.count else { return nil }
            (open, close) = (marks[first], marks[first + 1])
        } else {
            // Outside a quote nobody counts pairs: the previous one and the next one apply, or the
            // first pair ahead.
            guard let start = marks.last(where: { $0 < cursor }) ?? marks.first, let end = marks.first(where: { $0 > max(start, cursor) }) else { return nil }
            (open, close) = (start, end)
        }
        guard around else { return open + 1..<close }
        var low = open, high = close + 1
        while isBlank(line, high) { high += 1 }
        if high == close + 1 { while isBlank(line, low - 1) { low -= 1 } }
        return low..<high
    }

    private static func brackets(_ line: [Character], _ cursor: Int, around: Bool) -> Range<Int>? {
        /// Walks to a parenthesis that nobody closed (backward) or opened (forward).
        func unmatched(from col: Int, _ step: Int) -> Int? {
            var depth = 0, i = col + step
            let wanted: Character = step > 0 ? ")" : "("
            while line.indices.contains(i) {
                if line[i] == wanted {
                    if depth == 0 { return i }
                    depth -= 1
                } else if line[i] == (step > 0 ? "(" : ")") { depth += 1 }
                i += step
            }
            return nil
        }
        let inside = line[cursor] == "(" ? cursor : unmatched(from: cursor, -1)
        guard let open = inside ?? line.indices.first(where: { $0 > cursor && line[$0] == "(" }), let close = unmatched(from: open, 1) else { return nil }
        return around ? open..<close + 1 : open + 1..<close
    }

    /// The line after the operator. `y` doesn't change it.
    public func line(after op: String) -> [Character] {
        guard let range, op != "y" else { return line }
        return Array(line[..<range.lowerBound] + line[range.upperBound...])
    }

    /// Where the cursor ends up after the operator.
    public func landing(after op: String) -> Int {
        guard let range else { return cursor }
        return op == "d" ? min(range.lowerBound, max(line(after: op).count - 1, 0)) : range.lowerBound
    }
}
