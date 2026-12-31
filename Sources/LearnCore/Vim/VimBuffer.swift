import Foundation

/// Where lines, words and pairs are in a text. Positions are `NSString` ones, as in the editor.
struct VimBuffer {
    let s: NSString
    /// Where the last line ends: the end of the text, or the final break, which only closes its line.
    let end: Int
    /// Without `endsInBreak`, after the last `\n` there is one more line, empty.
    init(_ s: NSString, endsInBreak: Bool = false) {
        self.s = s
        end = endsInBreak && s.hasSuffix("\n") ? s.length - 1 : s.length
    }

    private static let newline: unichar = 10
    private static let wordCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))

    func at(_ i: Int) -> unichar? { i >= 0 && i < end ? s.character(at: i) : nil }
    func isBreak(_ i: Int) -> Bool { at(i) == Self.newline }
    func isBlank(_ i: Int) -> Bool { at(i) == 32 || at(i) == 9 }

    // MARK: lines

    func lineStart(_ i: Int) -> Int {
        var j = min(i, end)
        while j > 0, !isBreak(j - 1) { j -= 1 }
        return j
    }
    /// The position of the break, or the end of the text.
    func lineEnd(_ i: Int) -> Int {
        var j = min(i, end)
        while j < end, !isBreak(j) { j += 1 }
        return j
    }
    func nextLine(_ i: Int) -> Int? { let f = lineEnd(i); return f < end ? f + 1 : nil }
    func previousLine(_ i: Int) -> Int? { let c = lineStart(i); return c > 0 ? lineStart(c - 1) : nil }
    func isEmptyLine(_ i: Int) -> Bool { lineStart(i) == lineEnd(i) }
    func firstNonBlank(_ i: Int) -> Int {
        var j = lineStart(i)
        let f = lineEnd(i)
        while j < f, isBlank(j) { j += 1 }
        return j == f ? lastInLine(i) : j
    }
    func indent(_ i: Int) -> String {
        let a = lineStart(i), f = lineEnd(i)
        var j = a
        while j < f, isBlank(j) { j += 1 }
        return s.substring(with: NSRange(location: a, length: j - a))
    }
    /// The last character of the line, where the Normal mode cursor stops.
    func lastInLine(_ i: Int) -> Int { let c = lineStart(i), f = lineEnd(i); return f > c ? before(f) : c }
    func line(_ number: Int) -> Int {
        var j = 0
        for _ in 1..<max(1, number) { guard let k = nextLine(j) else { break }; j = k }
        return j
    }
    var lineCount: Int { var n = 1, j = 0; while let k = nextLine(j) { n += 1; j = k }; return n }
    /// The start of the line `n` below (or above), stopping at the last one; `nil` if there is none left.
    func skipLines(_ i: Int, _ n: Int) -> Int? {
        let a = lineStart(i)
        var j = a
        for _ in 0..<abs(n) { guard let k = n > 0 ? nextLine(j) : previousLine(j) else { break }; j = k }
        return n != 0 && j == a ? nil : j
    }

    // MARK: characters

    /// An emoji or a letter with a separate accent takes more than one position and counts as one.
    func after(_ i: Int) -> Int { i < end ? NSMaxRange(s.rangeOfComposedCharacterSequence(at: i)) : end }
    func before(_ i: Int) -> Int { i > 0 ? s.rangeOfComposedCharacterSequence(at: i - 1).location : 0 }
    func characterStart(_ i: Int) -> Int { i < end ? s.rangeOfComposedCharacterSequence(at: max(0, i)).location : end }

    /// The visible column, with tabs every four. The Normal mode cursor sits at the right end of a
    /// tab.
    func column(_ i: Int, atTabEnd: Bool = false) -> Int {
        if atTabEnd, at(i) == 9 { return (column(i) / 4 + 1) * 4 - 1 }
        var j = lineStart(i), c = 0
        while j < i { c = at(j) == 9 ? (c / 4 + 1) * 4 : c + 1; j = after(j) }
        return c
    }
    func positionAt(_ column: Int, inLine i: Int, toBreak: Bool) -> Int {
        var j = lineStart(i), c = 0
        let u = toBreak ? lineEnd(i) : lastInLine(i)
        while j < u {
            let k = at(j) == 9 ? (c / 4 + 1) * 4 : c + 1
            if k > column { break }
            c = k; j = after(j)
        }
        return j
    }

    // MARK: words

    enum Kind { case blank, word, symbol }
    func kind(_ i: Int, _ big: Bool) -> Kind {
        guard let c = at(i), c != 32, c != 9, c != Self.newline else { return .blank }
        if big { return .word }
        return Unicode.Scalar(c).map(Self.wordCharacters.contains) ?? false ? .word : .symbol
    }
    // vim moves through words one character at a time, and the end of each line counts as a cell.
    // The four functions below stop in the same places as vim's.

    private enum Step { case sameLine, lineEnd, otherLine, finished }
    private func atEdge(_ i: Int) -> Bool { i >= end || isBreak(i) }
    private func atColumnZero(_ i: Int) -> Bool { i == 0 || isBreak(i - 1) }
    private func isAtEmptyLine(_ i: Int) -> Bool { atEdge(i) && atColumnZero(i) }
    private func forward(_ i: inout Int) -> Step {
        if atEdge(i) { if i < end { i += 1; return .otherLine } else { return .finished } }
        i = after(i)
        return atEdge(i) ? .lineEnd : .sameLine
    }
    private func backward(_ i: inout Int) -> Step {
        guard i > 0 else { return .finished }
        let other = isBreak(i - 1)
        i = other ? i - 1 : before(i)
        return other ? .otherLine : .sameLine
    }
    /// Skips over what is of this class; true if the text ran out first.
    private func skip(_ i: inout Int, _ c: Kind, _ big: Bool, _ advance: (inout Int) -> Step) -> Bool {
        while kind(i, big) == c { if advance(&i) == .finished { return true } }
        return false
    }

    /// `w`. With `stopsAtLine`, used by operators, the last word doesn't go past the end of the line.
    func nextWord(_ start: Int, _ count: Int, _ big: Bool, stopsAtLine: Bool) -> Int {
        var i = start
        for remaining in (0..<count).reversed() {
            let c = kind(i, big), lastLine = lineEnd(i) == end, stops = stopsAtLine && remaining == 0
            var p = forward(&i)
            if p == .finished || p != .sameLine && lastLine { return i }
            if p != .sameLine, stops { return i }
            if c != .blank {
                while kind(i, big) == c {
                    p = forward(&i)
                    if p == .finished || p != .sameLine && stops { return i }
                }
            }
            while kind(i, big) == .blank, !isAtEmptyLine(i) {
                p = forward(&i)
                if p == .finished || p != .sameLine && (lastLine || stops) { return i }
            }
        }
        return i
    }
    /// `b`. Only fails when one of the words in the count would start before the text.
    func previousWord(_ start: Int, _ count: Int, _ big: Bool) -> (position: Int, found: Bool) {
        var i = start
        words: for _ in 0..<count {
            if backward(&i) == .finished { return (i, false) }
            while kind(i, big) == .blank {
                if isAtEmptyLine(i) { continue words }
                if backward(&i) == .finished { return (i, true) }
            }
            if skip(&i, kind(i, big), big, backward) { return (i, true) }
            _ = forward(&i)
        }
        return (i, true)
    }
    /// `e`, and the `w` of `cw`. `staying`: a cursor already at the end of the word stays.
    func wordEnd(_ start: Int, _ count: Int, _ big: Bool, staying: Bool = false, stopsAtEmpty: Bool = false) -> (position: Int, found: Bool) {
        var i = start, staying = staying
        words: for _ in 0..<count {
            defer { staying = false }
            let c = kind(i, big)
            if forward(&i) == .finished { return (i, false) }
            if kind(i, big) == c, c != .blank {
                if skip(&i, c, big, forward) { return (beforeEnd(i), count == 1) }
            } else if !staying || c == .blank {
                while kind(i, big) == .blank {
                    if stopsAtEmpty, isAtEmptyLine(i) { continue words }
                    if forward(&i) == .finished { return (i, false) }
                }
                if skip(&i, kind(i, big), big, forward) { return (beforeEnd(i), count == 1) }
            }
            _ = backward(&i)
        }
        return (i, true)
    }
    private func beforeEnd(_ i: Int) -> Int { atColumnZero(i) ? i : before(i) }
    /// `ge`. When the text runs out before the count, the cursor stays where it got to.
    func previousWordEnd(_ start: Int, _ count: Int, _ big: Bool) -> (position: Int, found: Bool) {
        var i = start
        for _ in 0..<count {
            let c = kind(i, big)
            if backward(&i) == .finished { return (i, false) }
            if c != .blank, skip(&i, c, big, backward) { return (i, true) }
            while kind(i, big) == .blank, !isAtEmptyLine(i) { if backward(&i) == .finished { return (i, true) } }
        }
        return (i, true)
    }

    private func startInLine(_ start: Int, _ big: Bool) -> Int {
        let c = kind(start, big)
        var i = start
        while !atColumnZero(i), kind(before(i), big) == c { i = before(i) }
        return i
    }
    /// `iw` and `aw`: the start and the last character, which can be before the start on an empty line.
    private func wholeWord(_ start: Int, _ big: Bool, _ around: Bool, _ count: Int) -> Span {
        func stepBack(_ i: inout Int) {
            if atColumnZero(i) { if backward(&i) == .otherLine, !atColumnZero(i) { _ = backward(&i) } } else { i = before(i) }
        }
        var a = startInLine(start, big), b = a, wantsBlank = false
        if (kind(a, big) == .blank) == around {
            let e = wordEnd(a, 1, big, staying: true, stopsAtEmpty: true)
            guard e.found else { return Span(start: a, stop: e.position, found: false) }
            b = e.position
        } else {
            b = nextWord(a, 1, big, stopsAtLine: true)
            stepBack(&b)
            wantsBlank = around
        }
        // The count can stop at the start of a line, and then the break before it is left out.
        var stopsAtLineStart = false
        for left in (1..<max(1, count)).reversed() {
            stopsAtLineStart = false
            var p = forward(&b)
            if p == .otherLine || p == .lineEnd, !atColumnZero(b) { p = forward(&b) }
            if p == .finished { return Span(start: a, stop: b, found: false) }
            // `aw` takes the word and the blank after it, or the blank and the word after it.
            if around != (kind(b, big) == .blank) {
                b = nextWord(b, 1, big, stopsAtLine: true)
                if b >= end, left > 1 { return Span(start: a, stop: b, found: false) }
                stopsAtLineStart = atColumnZero(b)
                if !stopsAtLineStart { b = before(b) }
            } else {
                let e = wordEnd(b, 1, big, staying: true, stopsAtEmpty: true)
                guard e.found else { return Span(start: a, stop: e.position, found: false) }
                b = e.position
            }
        }
        // With no space after, it takes the one before, except when that is the line's indent.
        if wantsBlank, stopsAtLineStart || kind(b, big) != .blank, !atColumnZero(a) {
            let j = startInLine(before(a), big)
            if kind(j, big) == .blank, !atColumnZero(j) { a = j }
        }
        let last = max(a, b)
        if stopsAtLineStart, b > a { return Span(start: a, stop: b - 1, last: b, stopsAtLineStart: true) }
        return Span(start: min(a, b), stop: atEdge(last) ? last : after(last), last: last)
    }

    // MARK: paragraphs

    /// Only blanks before this position on its line.
    func inIndent(_ i: Int) -> Bool { var j = lineStart(i); while j < i, isBlank(j) { j += 1 }; return j == i }

    /// `{` and `}`: the empty line after the paragraph, or the end of the text. `nil` when the text
    /// runs out before the count.
    func paragraph(from i: Int, _ count: Int, forward: Bool) -> Int? {
        var j = lineStart(i)
        for remaining in (0..<count).reversed() {
            var inside = !isEmptyLine(j)
            repeat {
                guard let k = forward ? nextLine(j) : previousLine(j) else {
                    return remaining > 0 ? nil : forward ? end : 0
                }
                j = k
                if !isEmptyLine(j) { inside = true }
            } while !inside || !isEmptyLine(j)
        }
        return j
    }

    // MARK: pairs

    private static let pairs: [(unichar, unichar)] = ["()", "[]", "{}", "<>"].map { let a = Array($0.utf16); return (a[0], a[1]) }

    private func match(_ i: Int, _ opening: unichar, _ closing: unichar, forward: Bool) -> Int? {
        var depth = 0, j = i
        while j >= 0, j < end {
            let c = s.character(at: j)
            if c == opening { depth += forward ? 1 : -1 } else if c == closing { depth += forward ? -1 : 1 }
            if depth == 0 { return j }
            j += forward ? 1 : -1
        }
        return nil
    }
    /// `%`: the first pair on the line, from the cursor on, and its match.
    func matchingPair(_ i: Int) -> Int? {
        let f = lineEnd(i)
        var j = i
        while j < f {
            let c = s.character(at: j)
            for (a, b) in Self.pairs.prefix(3) {
                if c == a { return match(j, a, b, forward: true) }
                if c == b { return match(j, a, b, forward: false) }
            }
            j += 1
        }
        return nil
    }

    // MARK: text objects

    struct Span {
        var start: Int, stop: Int, linewise = false
        /// Where the visual mode cursor stops; without it, on the character before `stop`.
        var last: Int?
        /// The end would be the start of a line: with only blanks before the object, it takes the
        /// whole lines.
        var stopsAtLineStart = false
        /// False when the text ran out before the count: `stop` is where the search stopped.
        var found = true
    }

    func textObject(_ c: Character, around: Bool, at i: Int, count: Int) -> Span? {
        switch c {
        case "w", "W": wholeWord(i, c == "W", around, count)
        case "(", ")", "b": block(i, Self.pairs[0], around, count)
        case "[", "]": block(i, Self.pairs[1], around, count)
        case "{", "}", "B": block(i, Self.pairs[2], around, count)
        case "<", ">": block(i, Self.pairs[3], around, count)
        case "\"", "'", "`": quotes(i, c.utf16.first!, around)
        case "p": paragraph(i, around, count)
        default: nil
        }
    }

    private func block(_ i: Int, _ pair: (unichar, unichar), _ around: Bool, _ count: Int) -> Span? {
        guard end > 0 else { return nil }
        var opening = min(i, end - 1), climbs = true
        func climb(_ start: Int) -> Int? {
            var depth = 1, j = start
            while j >= 0 {
                let c = s.character(at: j)
                if c == pair.1 { depth += 1 } else if c == pair.0 { depth -= 1; if depth == 0 { return j } }
                j -= 1
            }
            return nil
        }
        if at(opening) != pair.0 {
            if let j = climb(opening - 1) { opening = j } else {
                // Outside any pair, the next one counts, as in vim 9.1, and the count goes into the
                // ones inside it.
                var depth = 0, left = max(1, count)
                while opening < end {
                    if at(opening) == pair.1 { depth += 1 } else if at(opening) == pair.0 {
                        if depth > 0 { depth -= 1 } else { left -= 1; if left == 0 { break } }
                    }
                    opening += 1
                }
                guard opening < end else { return nil }
                climbs = false
            }
        }
        if climbs { for _ in 1..<max(1, count) { guard let j = climb(opening - 1) else { return nil }; opening = j } }
        guard let closing = match(opening, pair.0, pair.1, forward: true), closing >= i || count > 1 else { return nil }
        if around { return Span(start: opening, stop: closing + 1) }
        // A block opened across several lines loses the inner lines, and the braces stay where they are.
        let a = lineStart(closing)
        let start = isBreak(opening + 1) ? opening + 2 : opening + 1
        if a > start, inIndent(closing) { return Span(start: start, stop: a - 1, linewise: inIndent(start)) }
        return Span(start: min(start, closing), stop: a == start && inIndent(closing) ? start : closing)
    }

    private func quotes(_ i: Int, _ quote: unichar, _ around: Bool) -> Span? {
        let a = lineStart(i), f = lineEnd(i)
        var hits: [Int] = [], j = a
        while j < f {
            if at(j) == 92 { j += 2; continue }
            if at(j) == quote { hits.append(j) }
            j += 1
        }
        for k in stride(from: 0, to: hits.count - 1, by: 2) where hits[k + 1] >= i {
            var start = hits[k], stop = hits[k + 1] + 1
            guard around else { return Span(start: start + 1, stop: stop - 1) }
            if isBlank(stop) { while stop < f, isBlank(stop) { stop += 1 } } else { while start > a, isBlank(start - 1) { start -= 1 } }
            return Span(start: start, stop: stop)
        }
        return nil
    }

    private func isBlankLine(_ i: Int) -> Bool { var j = lineStart(i); let f = lineEnd(i); while j < f, isBlank(j) { j += 1 }; return j == f }

    /// `ip` counts paragraphs and the blanks between them one by one; `ap` takes each paragraph
    /// with the blanks after it.
    private func paragraph(_ i: Int, _ around: Bool, _ count: Int) -> Span? {
        let blank = isBlankLine(i)
        var start = lineStart(i)
        while let k = previousLine(start), isBlankLine(k) == blank { start = k }
        var stop = lineStart(i), left = max(1, count)
        func advance(_ blank: Bool) -> Bool {
            guard let k = nextLine(stop), isBlankLine(k) == blank else { return false }
            stop = k
            while let k = nextLine(stop), isBlankLine(k) == blank { stop = k }
            return true
        }
        _ = advance(blank)
        if around {
            // From a blank, the first paragraph is the one below; from text, it is that one.
            if !blank { _ = advance(true); left -= 1 }
            while left > 0 {
                guard advance(false) else { return nil }
                left -= 1
                if left > 0 || !blank { _ = advance(true) }
            }
            if !blank, !isBlankLine(stop) { while let k = previousLine(start), isBlankLine(k) { start = k } }
        } else {
            var next = !blank
            for _ in 1..<left { guard advance(next) else { return nil }; next.toggle() }
        }
        return Span(start: start, stop: lineEnd(stop), linewise: true)
    }
}
