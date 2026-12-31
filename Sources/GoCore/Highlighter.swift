import Foundation
import LearnCore

/// Lexical highlighting for Go: reads the whole text once, without parsing the grammar.
public enum Highlighter {
    static let keywords: Set<String> = [
        "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
        "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range",
        "return", "select", "struct", "switch", "type", "var",
    ]
    static let types: Set<String> = [
        "bool", "byte", "complex64", "complex128", "error", "float32", "float64", "int", "int8",
        "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64",
        "uintptr", "any", "comparable",
    ]
    static let builtins: Set<String> = [
        "append", "cap", "clear", "close", "complex", "copy", "delete", "imag", "len", "make",
        "max", "min", "new", "panic", "print", "println", "real", "recover",
    ]
    static let constants: Set<String> = ["true", "false", "nil", "iota"]

    public static func go(_ text: String) -> [HighlightSpan] {
        let u = Array(text.utf16)
        var spans: [HighlightSpan] = []
        var i = 0
        func add(_ start: Int, _ end: Int, _ kind: HighlightKind) {
            spans.append(HighlightSpan(range: NSRange(location: start, length: end - start), kind: kind))
        }
        func at(_ j: Int) -> UInt16 { j >= 0 && j < u.count ? u[j] : 0 }
        /// The previous word, skipping spaces: decides whether `Name` after `type` or `]` is a type.
        var previousWord = ""

        while i < u.count {
            let c = u[i]
            let start = i
            // Comments: `//` to the end of the line and `/* */`, which don't nest in Go.
            if c == 0x2F, at(i + 1) == 0x2F {
                while i < u.count, u[i] != 0x0A { i += 1 }
                add(start, i, .comment)
                continue
            }
            if c == 0x2F, at(i + 1) == 0x2A {
                i += 2
                while i < u.count, !(u[i] == 0x2A && at(i + 1) == 0x2F) { i += 1 }
                i = min(u.count, i + 2)
                add(start, i, .comment)
                continue
            }
            // Interpreted strings: "...", with escapes, on a single line.
            if c == 0x22 {
                i += 1
                while i < u.count, u[i] != 0x22, u[i] != 0x0A {
                    if u[i] == 0x5C { i += 1 }
                    i += 1
                }
                i = min(u.count, i + 1)
                add(start, i, .string)
                continue
            }
            // Raw strings: `...`, can span several lines.
            if c == 0x60 {
                i += 1
                while i < u.count, u[i] != 0x60 { i += 1 }
                i = min(u.count, i + 1)
                add(start, i, .string)
                continue
            }
            // Runes: 'a', '\n', 'é'.
            if c == 0x27 {
                i += 1
                while i < u.count, u[i] != 0x27, u[i] != 0x0A {
                    if u[i] == 0x5C { i += 1 }
                    i += 1
                }
                i = min(u.count, i + 1)
                add(start, i, .string)
                continue
            }
            if isDigit(c) || (c == 0x2E && isDigit(at(i + 1))) {
                while i < u.count, isIdentPart(u[i]) || u[i] == 0x2E
                    || ((u[i] == 0x2B || u[i] == 0x2D) && (at(i - 1) == 0x65 || at(i - 1) == 0x45)) { i += 1 }
                add(start, i, .number)
                continue
            }
            if isIdentStart(c) {
                while i < u.count, isIdentPart(u[i]) { i += 1 }
                let word = String(utf16CodeUnits: Array(u[start..<i]), count: i - start)
                var j = i
                while j < u.count, u[j] == 0x20 { j += 1 }
                let calls = at(j) == 0x28
                if keywords.contains(word) {
                    add(start, i, .keyword)
                } else if constants.contains(word) {
                    add(start, i, .constant)
                } else if builtins.contains(word), calls {
                    add(start, i, .builtin)
                } else if types.contains(word) {
                    add(start, i, .type)
                } else if previousWord == "type" {
                    add(start, i, .type)
                } else if let first = word.unicodeScalars.first, CharacterSet.uppercaseLetters.contains(first),
                          !calls, at(start - 1) != 0x2E || at(j) == 0x7B {
                    // `Point{`, `*Point`, `[]Point`: an exported name that isn't called and doesn't
                    // come after a dot (field) is usually a type.
                    add(start, i, .type)
                } else if calls {
                    add(start, i, .function)
                }
                previousWord = word
                continue
            }
            if c == 0x20 || c == 0x09 || c == 0x0D { i += 1; continue }
            if c == 0x0A { i += 1; previousWord = ""; continue }
            previousWord = ""
            if "{}()[];,.:".utf16.contains(c) { add(start, i + 1, .punctuation) }
            else { add(start, i + 1, .op) }
            i += 1
        }
        return spans
    }

    static func isDigit(_ c: UInt16) -> Bool { c >= 0x30 && c <= 0x39 }

    static func isIdentStart(_ c: UInt16) -> Bool {
        (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F || c >= 0xC0
    }

    static func isIdentPart(_ c: UInt16) -> Bool { isIdentStart(c) || isDigit(c) }
}
