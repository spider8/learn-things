import LearnCore

/// A figure's text in cells, with each one's position in UTF-16 units: the same as `s.pos` in the exercises.
public struct TextCells: Sendable, Hashable {
    public let chars: [Character]
    /// The start of each cell, and at the end the text length.
    public let offsets: [Int]

    public init(_ text: String) {
        chars = Array(text)
        offsets = chars.reduce(into: [0]) { $0.append($0.last! + $1.utf16.count) }
    }

    public func text(_ range: Range<Int>) -> String { String(chars[range]) }

    /// The range of cells in text positions.
    public func units(_ range: Range<Int>) -> Range<Int> { offsets[range.lowerBound]..<offsets[range.upperBound] }
}

/// A figure's token: the class and the cells it occupies.
public struct CellToken: Sendable, Hashable {
    public let type: String
    public let range: Range<Int>

    public init(type: String, range: Range<Int>) {
        self.type = type
        self.range = range
    }
}

private func isDigit(_ char: Character) -> Bool { ("0"..."9").contains(char) && char.isASCII }
private func isLetter(_ char: Character) -> Bool { char.isASCII && char.isLetter || char == "_" }
private func isSpace(_ char: Character) -> Bool { [" ", "\t", "\r", "\n", "\r\n"].contains(char) }

// MARK: - The loop

/// The loop of a handwritten tokenizer: the first character picks a path, and the path goes to the
/// end of the token.
public enum TokenLoop {
    public enum Path: Int, CaseIterable, Sendable { case space, number, word, op, none }

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case look, skip, emit, error, end }

        public let kind: Kind
        public let path: Path?
        /// The cell where the loop's round started, and the next one to read.
        public let from: Int
        public let head: Int
        public let tokens: [CellToken]
    }

    public static let keywords: Set<String> = ["let", "if", "else", "while"]
    public static let operators = ["<=", ">=", "==", "!=", "&&", "||", "<", ">", "=", "!", "+", "-", "*", "/", "(", ")", "{", "}", ",", ";"]

    public static func path(for char: Character) -> Path {
        if isSpace(char) { return .space }
        if isDigit(char) { return .number }
        if isLetter(char) { return .word }
        return operators.contains { $0.first == char } ? .op : .none
    }

    public static func trace(_ text: String) -> [Step] {
        let chars = Array(text)
        var steps: [Step] = [], tokens: [CellToken] = []
        var head = 0
        while head < chars.count {
            let from = head, path = path(for: chars[from])
            steps.append(Step(kind: .look, path: path, from: from, head: head, tokens: tokens))
            var type: String?
            switch path {
            case .space:
                while head < chars.count, isSpace(chars[head]) { head += 1 }
                steps.append(Step(kind: .skip, path: path, from: from, head: head, tokens: tokens))
                continue
            case .number:
                while head < chars.count, isDigit(chars[head]) { head += 1 }
                if head + 1 < chars.count, chars[head] == ".", isDigit(chars[head + 1]) {
                    head += 1
                    while head < chars.count, isDigit(chars[head]) { head += 1 }
                }
                type = "num"
            case .word:
                while head < chars.count, isLetter(chars[head]) || isDigit(chars[head]) { head += 1 }
                type = keywords.contains(String(chars[from..<head])) ? "kw" : "ident"
            case .op:
                let rest = String(chars[from...].prefix(2))
                if let found = operators.first(where: rest.hasPrefix) {
                    head += found.count
                    type = "op"
                }
            case .none: break
            }
            guard let type else {
                steps.append(Step(kind: .error, path: Path.none, from: from, head: from, tokens: tokens))
                return steps
            }
            tokens.append(CellToken(type: type, range: from..<head))
            steps.append(Step(kind: .emit, path: path, from: from, head: head, tokens: tokens))
        }
        steps.append(Step(kind: .end, path: nil, from: head, head: head, tokens: tokens))
        return steps
    }
}

// MARK: - Line and column

/// The start of each line of a text, and the binary search that finds the line of a position.
public struct LineTable: Sendable, Hashable {
    public struct Probe: Sendable, Hashable {
        /// The lines still possible, starting from 0.
        public let candidates: ClosedRange<Int>
        /// The line asked about.
        public let middle: Int
        /// It starts at the position or before: the answer is it or a later one.
        public let startsBefore: Bool
    }

    public let starts: [Int]

    public init(_ text: String) {
        starts = text.utf16.enumerated().reduce(into: [0]) { if $1.element == 10 { $0.append($1.offset + 1) } }
    }

    public func probes(for position: Int) -> [Probe] {
        var low = 0, high = starts.count - 1, probes: [Probe] = []
        while low < high {
            let middle = (low + high + 1) / 2, startsBefore = starts[middle] <= position
            probes.append(Probe(candidates: low...high, middle: middle, startsBefore: startsBefore))
            if startsBefore { low = middle } else { high = middle - 1 }
        }
        return probes
    }

    /// Line and column, counted from 1.
    public func place(of position: Int) -> (line: Int, column: Int) {
        let line = starts.lastIndex { $0 <= position } ?? 0
        return (line + 1, position - starts[line] + 1)
    }
}

// MARK: - Strings with escapes

/// The first quoted string on a line of code: each piece written and what it is worth.
public struct StringReading: Sendable, Hashable {
    public struct Piece: Sendable, Hashable {
        /// The piece's cells in the code.
        public let range: Range<Int>
        /// The value in UTF-16 units: just one, except for an emoji written directly.
        public let value: [UInt16]
        public let isEscape: Bool
    }

    public enum Ending: Sendable, Hashable {
        /// There are no quotes on the line.
        case noString
        /// The closing quote is in this cell.
        case closed(Int)
        case unclosed
        /// The backslash that starts no escape.
        case badEscape(Int)
    }

    /// The cell of the opening quote.
    public let start: Int
    public let pieces: [Piece]
    public let ending: Ending

    public var value: [UInt16] { pieces.flatMap(\.value) }

    public init(_ text: String) {
        let chars = Array(text)
        guard let start = chars.firstIndex(of: "\"") else {
            (self.start, pieces, ending) = (0, [], .noString)
            return
        }
        let letters: [Character: String] = ["n": "\n", "t": "\t", "\"": "\"", "\\": "\\"]
        var pieces: [Piece] = [], at = start + 1
        var ending = Ending.unclosed
        while at < chars.count {
            if chars[at] == "\"" { ending = .closed(at); break }
            guard chars[at] == "\\" else {
                pieces.append(Piece(range: at..<at + 1, value: Array(chars[at].utf16), isEscape: false))
                at += 1
                continue
            }
            let next = at + 1 < chars.count ? chars[at + 1] : nil
            let digits = chars[min(at + 2, chars.count)..<min(at + 6, chars.count)]
            if let next, let value = letters[next] {
                pieces.append(Piece(range: at..<at + 2, value: Array(value.utf16), isEscape: true))
                at += 2
            } else if next == "u", digits.count == 4, digits.allSatisfy({ $0.isASCII && $0.isHexDigit }), let unit = UInt16(String(digits), radix: 16) {
                pieces.append(Piece(range: at..<at + 6, value: [unit], isEscape: true))
                at += 6
            } else {
                ending = .badEscape(at)
                break
            }
        }
        (self.start, self.pieces, self.ending) = (start, pieces, ending)
    }
}

// MARK: - Carrying on after an error

/// The same text read with three reactions to an error. The language is that of the `tok-erros` exercise.
public struct LexerRecovery: Sendable, Hashable {
    public enum Policy: CaseIterable, Sendable { case stop, each, grouped }

    public let tokens: [CellToken]
    /// The position of each error, in UTF-16 units.
    public let errors: [Int]
    /// The cells that became neither token nor space.
    public let skipped: Set<Int>
    /// How far the reading got.
    public let end: Int

    public init(_ text: String, policy: Policy) {
        let cells = TextCells(text), chars = cells.chars
        let symbols: Set<Character> = ["+", "-", "*", "/", "=", "(", ")", ",", ";"]
        var tokens: [CellToken] = [], errors: [Int] = [], skipped: Set<Int> = []
        var at = 0, grouping = false
        loop: while at < chars.count {
            let from = at, char = chars[at]
            if isSpace(char) { at += 1; grouping = false; continue }
            if isDigit(char) {
                while at < chars.count, isDigit(chars[at]) { at += 1 }
                tokens.append(CellToken(type: "num", range: from..<at))
            } else if isLetter(char) {
                while at < chars.count, isLetter(chars[at]) || isDigit(chars[at]) { at += 1 }
                tokens.append(CellToken(type: "ident", range: from..<at))
            } else if symbols.contains(char) {
                at += 1
                tokens.append(CellToken(type: "op", range: from..<at))
            } else if char == "\"" {
                at = chars[(from + 1)...].firstIndex(of: "\"").map { $0 + 1 } ?? chars.count
                let closed = at - from > 1 && chars[at - 1] == "\""
                if !closed {
                    errors.append(cells.offsets[from])
                    if policy == .stop { at = from; break loop }
                }
                tokens.append(CellToken(type: "str", range: from..<at))
            } else {
                switch policy {
                case .stop:
                    errors.append(cells.offsets[from])
                    break loop
                case .each: errors += cells.offsets[from]..<cells.offsets[from + 1]
                case .grouped: if !grouping { errors.append(cells.offsets[from]) }
                }
                skipped.insert(from)
                at += 1
                grouping = true
                continue
            }
            grouping = false
        }
        (self.tokens, self.errors, self.skipped, end) = (tokens, errors, skipped, at)
    }
}

// MARK: - Modes

/// The mode stack of a text with code between braces, that of the `tok-interpolacao` exercise.
public enum ModeStack {
    public enum Mode: Sendable, Hashable { case text, code, brace }

    public struct Level: Sendable, Hashable {
        public let mode: Mode
        /// The cell where it opened.
        public let start: Int
    }

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case begin, token, push, pop, unclosed, unexpected, badEscape, end }

        public let kind: Kind
        /// As casas lidas neste passo.
        public let range: Range<Int>
        public let stack: [Level]
        /// The level this step popped.
        public let popped: Level?
        public let tokens: [CellToken]
    }

    public static func trace(_ text: String) -> [Step] {
        let chars = Array(text)
        let symbols: Set<Character> = ["+", "-", "*", "/", "(", ")", ".", ",", ":"], escapes: Set<Character> = ["\"", "{", "\\"]
        var steps = [Step(kind: .begin, range: 0..<0, stack: [], popped: nil, tokens: [])]
        var stack: [Level] = [], tokens: [CellToken] = []
        var at = 0

        func read(to end: Int, _ type: String, push: Mode? = nil, pop: Bool = false) {
            let from = at
            let popped = pop ? stack.removeLast() : nil
            if let push { stack.append(Level(mode: push, start: from)) }
            at = end
            tokens.append(CellToken(type: type, range: from..<end))
            steps.append(Step(kind: push != nil ? .push : pop ? .pop : .token, range: from..<end, stack: stack, popped: popped, tokens: tokens))
        }
        func fail(_ kind: Step.Kind, at place: Int) -> [Step] {
            steps + [Step(kind: kind, range: place..<min(place + 1, chars.count), stack: stack, popped: nil, tokens: tokens)]
        }

        while true {
            let inText = stack.last?.mode == .text
            if !inText { while at < chars.count, isSpace(chars[at]) { at += 1 } }
            guard at < chars.count else { break }
            let char = chars[at]
            if inText {
                var end = at
                while end < chars.count, chars[end] != "\"", chars[end] != "{" {
                    if chars[end] == "\\" {
                        guard end + 1 < chars.count, escapes.contains(chars[end + 1]) else { break }
                        end += 1
                    }
                    end += 1
                }
                if end > at { read(to: end, "text") }
                else if char == "\"" { read(to: at + 1, "end", pop: true) }
                else if char == "{" { read(to: at + 1, "open", push: .code) }
                else { return fail(.badEscape, at: at) }
            } else if char == "\"" {
                read(to: at + 1, "begin", push: .text)
            } else if char == "{" {
                read(to: at + 1, "op", push: .brace)
            } else if char == "}" {
                guard let top = stack.last else { return fail(.unexpected, at: at) }
                read(to: at + 1, top.mode == .code ? "close" : "op", pop: true)
            } else {
                var end = at
                if isLetter(char) { while end < chars.count, isLetter(chars[end]) || isDigit(chars[end]) { end += 1 } }
                else if isDigit(char) { while end < chars.count, isDigit(chars[end]) { end += 1 } }
                else if symbols.contains(char) { end += 1 }
                guard end > at else { return fail(.unexpected, at: at) }
                read(to: end, isLetter(char) ? "ident" : isDigit(char) ? "num" : "op")
            }
        }
        if let open = stack.last { return fail(.unclosed, at: open.start) }
        return steps + [Step(kind: .end, range: at..<at, stack: [], popped: nil, tokens: tokens)]
    }
}
