import Foundation
import LearnCore

/// O realce do EBNF e dos valores dos testes; o do TypeScript é o `TypeScriptHighlighter`.
public enum Highlighter {
    // MARK: EBNF

    public static func ebnf(_ text: String) -> [HighlightSpan] {
        let u = Array(text.utf16)
        var spans: [HighlightSpan] = []
        var i = 0
        var lineStart = true
        func add(_ start: Int, _ end: Int, _ kind: HighlightKind) {
            spans.append(HighlightSpan(range: NSRange(location: start, length: end - start), kind: kind))
        }
        while i < u.count {
            let c = u[i]
            let start = i
            if c == 0x28, i + 1 < u.count, u[i + 1] == 0x2A { // (*
                i += 2
                while i + 1 < u.count, !(u[i] == 0x2A && u[i + 1] == 0x29) { i += 1 }
                i = min(u.count, i + 2)
                add(start, i, .comment)
                continue
            }
            if c == 0x22 || c == 0x27 {
                i += 1
                while i < u.count, u[i] != c, u[i] != 0x0A { i += 1 }
                i = min(u.count, i + 1)
                add(start, i, .terminal)
                lineStart = false
                continue
            }
            if c == 0x0A { lineStart = true; i += 1; continue }
            if c == 0x20 || c == 0x09 { i += 1; continue }
            if isIdentStart(c) {
                while i < u.count, isIdentPart(u[i]) || u[i] == 0x2D { i += 1 }
                var j = i
                while j < u.count, u[j] == 0x20 { j += 1 }
                let defines = lineStart && j < u.count && (u[j] == 0x3D || u[j] == 0x3A)
                add(start, i, defines ? .ruleName : .nonterminal)
                lineStart = false
                continue
            }
            add(start, i + 1, "|[]{}()".utf16.contains(c) ? .op : .punctuation)
            lineStart = false
            i += 1
        }
        return spans
    }

    // MARK: Valores formatados (saídas esperadas e obtidas)

    public static func value(_ text: String) -> [HighlightSpan] {
        TypeScriptHighlighter.highlight(text, keysBeforeColon: true)
    }

    // MARK: Classes de caractere

    static func isDigit(_ c: UInt16) -> Bool { c >= 0x30 && c <= 0x39 }

    static func isIdentStart(_ c: UInt16) -> Bool {
        (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F || c == 0x24 || c >= 0xC0
    }

    static func isIdentPart(_ c: UInt16) -> Bool { isIdentStart(c) || isDigit(c) }
}
