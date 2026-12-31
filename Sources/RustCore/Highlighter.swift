import Foundation
import LearnCore

/// Lexical Rust highlighting: reads the whole text once, without parsing the grammar.
public enum Highlighter {
    static let keywords: Set<String> = [
        "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern",
        "false", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub",
        "ref", "return", "self", "Self", "static", "struct", "super", "trait", "true", "type", "unsafe",
        "use", "where", "while", "gen",
    ]
    static let primitives: Set<String> = [
        "i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128", "usize",
        "f32", "f64", "bool", "char", "str",
    ]

    public static func rust(_ text: String) -> [HighlightSpan] {
        let u = Array(text.utf16)
        var spans: [HighlightSpan] = []
        var i = 0
        func add(_ start: Int, _ end: Int, _ kind: HighlightKind) {
            spans.append(HighlightSpan(range: NSRange(location: start, length: end - start), kind: kind))
        }
        func at(_ j: Int) -> UInt16 { j < u.count ? u[j] : 0 }

        while i < u.count {
            let c = u[i]
            let start = i
            // Comments: `//` to the end of the line, nested `/* */`.
            if c == 0x2F, at(i + 1) == 0x2F {
                while i < u.count, u[i] != 0x0A { i += 1 }
                add(start, i, .comment)
                continue
            }
            if c == 0x2F, at(i + 1) == 0x2A {
                var depth = 0
                repeat {
                    if at(i) == 0x2F, at(i + 1) == 0x2A { depth += 1; i += 2 }
                    else if at(i) == 0x2A, at(i + 1) == 0x2F { depth -= 1; i += 2 }
                    else { i += 1 }
                } while depth > 0 && i < u.count
                add(start, min(i, u.count), .comment)
                continue
            }
            // Attributes: `#[...]` and `#![...]`.
            if c == 0x23, at(i + 1) == 0x5B || (at(i + 1) == 0x21 && at(i + 2) == 0x5B) {
                var depth = 0
                while i < u.count {
                    if u[i] == 0x5B { depth += 1 }
                    if u[i] == 0x5D { depth -= 1; if depth == 0 { i += 1; break } }
                    if u[i] == 0x0A { break }
                    i += 1
                }
                add(start, i, .attribute)
                continue
            }
            // Raw strings: r"...", r#"..."#, br"...".
            if (c == 0x72 || (c == 0x62 && at(i + 1) == 0x72)), let end = rawString(u, from: c == 0x62 ? i + 1 : i) {
                i = end
                add(start, i, .string)
                continue
            }
            // Strings: "..." and b"...".
            if c == 0x22 || (c == 0x62 && at(i + 1) == 0x22) {
                i += c == 0x62 ? 2 : 1
                while i < u.count, u[i] != 0x22 {
                    if u[i] == 0x5C { i += 1 }
                    i += 1
                }
                i = min(u.count, i + 1)
                add(start, i, .string)
                continue
            }
            // Single quotes: a character ('a', '\n', '\u{1F980}') or a lifetime ('a, 'static).
            if c == 0x27 {
                if at(i + 1) == 0x5C {
                    var j = i + 2
                    while j < u.count, u[j] != 0x27, u[j] != 0x0A { j += 1 }
                    i = min(u.count, j + 1)
                    add(start, i, .string)
                    continue
                }
                if at(i + 2) == 0x27 || (isSurrogateLead(at(i + 1)) && at(i + 3) == 0x27) {
                    i += isSurrogateLead(at(i + 1)) ? 4 : 3
                    add(start, i, .string)
                    continue
                }
                if isIdentStart(at(i + 1)) {
                    i += 1
                    while i < u.count, isIdentPart(u[i]) { i += 1 }
                    add(start, i, .lifetime)
                    continue
                }
            }
            if isDigit(c) {
                while i < u.count, isIdentPart(u[i]) || (u[i] == 0x2E && isDigit(at(i + 1))) { i += 1 }
                add(start, i, .number)
                continue
            }
            if isIdentStart(c) {
                while i < u.count, isIdentPart(u[i]) { i += 1 }
                let word = String(utf16CodeUnits: Array(u[start..<i]), count: i - start)
                if at(i) == 0x21, at(i + 1) != 0x3D { // name! (but not name != …)
                    i += 1
                    add(start, i, .macro)
                } else if keywords.contains(word) {
                    add(start, i, .keyword)
                } else if primitives.contains(word) {
                    add(start, i, .type)
                } else if let first = word.unicodeScalars.first, CharacterSet.uppercaseLetters.contains(first) {
                    add(start, i, .type)
                } else {
                    var j = i
                    while j < u.count, u[j] == 0x20 { j += 1 }
                    // `f(` and `f::<T>(` are calls.
                    if at(j) == 0x28 || (at(j) == 0x3A && at(j + 1) == 0x3A && at(j + 2) == 0x3C) { add(start, i, .function) }
                }
                continue
            }
            if c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D { i += 1; continue }
            if "{}()[];,.:".utf16.contains(c) { add(start, i + 1, .punctuation) }
            else { add(start, i + 1, .op) }
            i += 1
        }
        return spans
    }

    /// The end of a raw string that starts at `r`, or nil if it isn't one.
    private static func rawString(_ u: [UInt16], from r: Int) -> Int? {
        var j = r + 1
        var hashes = 0
        while j < u.count, u[j] == 0x23 { hashes += 1; j += 1 }
        guard j < u.count, u[j] == 0x22 else { return nil }
        j += 1
        while j < u.count {
            if u[j] == 0x22 {
                var k = j + 1
                var closing = 0
                while k < u.count, u[k] == 0x23, closing < hashes { closing += 1; k += 1 }
                if closing == hashes { return k }
            }
            j += 1
        }
        return u.count
    }

    static func isDigit(_ c: UInt16) -> Bool { c >= 0x30 && c <= 0x39 }
    static func isSurrogateLead(_ c: UInt16) -> Bool { c >= 0xD800 && c <= 0xDBFF }

    static func isIdentStart(_ c: UInt16) -> Bool {
        (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F || c >= 0xC0
    }

    static func isIdentPart(_ c: UInt16) -> Bool { isIdentStart(c) || isDigit(c) }
}
