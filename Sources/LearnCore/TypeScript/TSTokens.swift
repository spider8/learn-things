import Foundation

/// A TypeScript symbol. Comments stay out of the list, kept in `TSTokens.comments`.
struct TSToken: Sendable {
    enum Kind { case word, number, string, regex, mark }

    let kind: Kind
    let text: String
    /// Positions in UTF-16, like the editor's.
    let start: Int
    let end: Int
    let startsLine: Bool

    func isMark(_ s: String) -> Bool { kind == .mark && text == s }
    func isWord(_ s: String) -> Bool { kind == .word && text == s }
}

/// The text split into symbols, with the match of each parenthesis, bracket and brace. It accepts
/// half-written code: that is where the learner asks for help.
struct TSTokens: @unchecked Sendable {
    let text: NSString
    private(set) var all: [TSToken] = []
    /// Comments, strings and RegExps: there is nothing to suggest inside them.
    private(set) var comments: [NSRange] = []
    private(set) var literals: [NSRange] = []
    /// The index of what closes each opening symbol, and vice versa; without a match, the end of the file.
    private(set) var pair: [Int]
    /// The index of the `(`, `[` or `{` around each symbol; -1 at the top.
    private(set) var parent: [Int]

    init(_ source: String) {
        text = source as NSString
        pair = []
        parent = []
        scan(Array(source.utf16))
        match()
    }

    private static let marks = ["...", "=>", "?.", "??", "===", "!==", "==", "!=", "<=", "&&", "||", "++", "--", "+=", "-=", "*=", "**"].map { Array($0.utf16) }
        .sorted { $0.count > $1.count }

    private mutating func scan(_ u: [UInt16]) {
        var i = 0
        var startsLine = true
        // The brace depth of each open `${`: the one that closes it returns to the template's text.
        var templates: [Int] = []
        var braces = 0

        func at(_ k: Int) -> UInt16 { k < u.count ? u[k] : 0 }
        func isPart(_ c: UInt16) -> Bool {
            (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39) || c == 0x5F || c == 0x24 || c >= 0xC0
        }
        func isDigit(_ c: UInt16) -> Bool { c >= 0x30 && c <= 0x39 }

        func add(_ kind: TSToken.Kind, from start: Int) {
            all.append(TSToken(kind: kind, text: String(decoding: u[start..<i], as: UTF16.self), start: start, end: i, startsLine: startsLine))
            startsLine = false
        }
        // From the start of a template, or from the `}` that closes a `${`, up to the next `${` or the end.
        func template() {
            let start = i
            i += 1
            while i < u.count, u[i] != 0x60 {
                if u[i] == 0x5C { i += 1 } else if u[i] == 0x24, at(i + 1) == 0x7B {
                    literals.append(NSRange(location: start, length: i - start))
                    add(.string, from: start)
                    let open = i
                    i += 2
                    add(.mark, from: open)
                    templates.append(braces)
                    return
                }
                i += 1
            }
            i = min(u.count, i + 1)
            literals.append(NSRange(location: start, length: i - start))
            add(.string, from: start)
        }
        func regexAllowed() -> Bool {
            guard let last = all.last else { return true }
            return switch last.kind {
            case .word: ["return", "typeof", "case", "of", "in"].contains(last.text)
            case .mark: ![")", "]", "}", "++", "--"].contains(last.text)
            default: false
            }
        }

        while i < u.count {
            let c = u[i], start = i
            if c == 0x0A { startsLine = true; i += 1; continue }
            if c == 0x20 || c == 0x09 || c == 0x0D || c == 0xA0 { i += 1; continue }
            if c == 0x2F, at(i + 1) == 0x2F {
                while i < u.count, u[i] != 0x0A { i += 1 }
                comments.append(NSRange(location: start, length: i - start))
                continue
            }
            if c == 0x2F, at(i + 1) == 0x2A {
                i += 2
                while i < u.count, !(u[i] == 0x2A && at(i + 1) == 0x2F) { i += 1 }
                i = min(u.count, i + 2)
                comments.append(NSRange(location: start, length: i - start))
                continue
            }
            if c == 0x60 { template(); continue }
            if c == 0x22 || c == 0x27 {
                i += 1
                while i < u.count, u[i] != c, u[i] != 0x0A { i += u[i] == 0x5C ? 2 : 1 }
                i = min(u.count, at(i) == c ? i + 1 : i)
                literals.append(NSRange(location: start, length: i - start))
                add(.string, from: start)
                continue
            }
            if c == 0x2F, regexAllowed() {
                var j = i + 1, inClass = false
                while j < u.count, u[j] != 0x0A, inClass || u[j] != 0x2F {
                    if u[j] == 0x5C { j += 1 } else if u[j] == 0x5B { inClass = true } else if u[j] == 0x5D { inClass = false }
                    j += 1
                }
                let closed = at(j) == 0x2F
                i = min(u.count, closed ? j + 1 : j)
                while closed, i < u.count, isPart(u[i]) { i += 1 }
                literals.append(NSRange(location: start, length: i - start))
                add(.regex, from: start)
                continue
            }
            if isDigit(c) || (c == 0x2E && isDigit(at(i + 1))) {
                while i < u.count, isPart(u[i]) || (u[i] == 0x2E && at(i + 1) != 0x2E) { i += 1 }
                add(.number, from: start)
                continue
            }
            if isPart(c) || (c == 0x23 && isPart(at(i + 1))) {
                i += 1
                while i < u.count, isPart(u[i]) { i += 1 }
                add(.word, from: start)
                continue
            }
            if c == 0x7D, templates.last == braces {
                templates.removeLast()
                let close = i
                i += 1
                add(.mark, from: close)
                i = close
                template()
                continue
            }
            if c == 0x7B { braces += 1 } else if c == 0x7D { braces = max(0, braces - 1) }
            let mark = Self.marks.first { m in m.indices.allSatisfy { at(i + $0) == m[$0] } }
            // `a?.5:b` is a ternary, not optional access.
            i += mark == Array("?.".utf16) && isDigit(at(i + 2)) ? 1 : mark?.count ?? 1
            add(.mark, from: start)
        }
    }

    static let closing = ["(": ")", "[": "]", "{": "}", "${": "}"]

    private mutating func match() {
        pair = Array(repeating: all.count, count: all.count)
        parent = Array(repeating: -1, count: all.count)
        var open: [Int] = []
        for (i, token) in all.enumerated() {
            if token.kind == .mark, [")", "]", "}"].contains(token.text),
               let k = open.lastIndex(where: { Self.closing[all[$0].text] == token.text }) {
                // What was left open in there has no match: the learner hasn't closed it yet.
                pair[open[k]] = i
                pair[i] = open[k]
                for lost in open[(k + 1)...] { pair[lost] = i }
                open.removeSubrange(k...)
            }
            parent[i] = open.last ?? -1
            if token.kind == .mark, Self.closing[token.text] != nil { open.append(i) }
        }
    }

    var count: Int { all.count }

    subscript(i: Int) -> TSToken? { all.indices.contains(i) ? all[i] : nil }

    func isMark(_ i: Int, _ s: String) -> Bool { self[i]?.isMark(s) == true }
    func isWord(_ i: Int, _ s: String) -> Bool { self[i]?.isWord(s) == true }

    /// The text between two symbols, on a single line.
    func slice(_ range: Range<Int>) -> String {
        guard let first = self[range.lowerBound], let last = self[range.upperBound - 1], first.start < last.end else { return "" }
        return text.substring(with: NSRange(location: first.start, length: last.end - first.start))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    /// Where the expression that starts at `i` ends: at a comma, a semicolon, at what closes its
    /// surroundings, or at a new line that doesn't continue it.
    func expressionEnd(from i: Int) -> Int {
        var k = i
        while k < count {
            let token = all[k]
            if token.kind == .mark, [";", ",", ")", "]", "}"].contains(token.text) { return k }
            if k > i, token.startsLine, endsExpression(k - 1), !(token.kind == .mark && !["{", "[", "(", "++", "--", "!"].contains(token.text)) { return k }
            if token.kind == .word, isMark(k + 1, "<"), let call = callAfterTypeArguments(at: k + 1) { k = call; continue }
            k = opens(k) ? pair[k] + 1 : k + 1
        }
        return count
    }

    /// In `new Map<string, number>()`, the `(` after the types; nil when the `<` is a comparison.
    func callAfterTypeArguments(at open: Int) -> Int? {
        var parser = TSParser(self, at: open)
        return !parser.arguments().isEmpty && isMark(parser.i, "(") ? parser.i : nil
    }

    func opens(_ i: Int) -> Bool { self[i].map { $0.kind == .mark && ["(", "[", "{", "${"].contains($0.text) } ?? false }

    /// The symbol can be the last one of a value.
    func endsExpression(_ i: Int) -> Bool {
        guard let token = self[i] else { return false }
        return switch token.kind {
        case .word: !Self.operators.contains(token.text)
        // `!` only closes a value when it comes after one: in `!lista` it negates.
        case .mark: token.text == "!" ? !token.startsLine && endsExpression(i - 1) : [")", "]", "}", "++", "--"].contains(token.text)
        default: true
        }
    }

    static let operators: Set<String> = [
        "return", "typeof", "case", "of", "in", "new", "await", "yield", "throw", "delete", "void", "else", "do", "instanceof", "as",
        "if", "for", "while", "switch", "catch", "const", "let", "var", "extends",
    ]
}
