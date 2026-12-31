import Foundation
import LearnCore

/// Lexical highlighting for shell (bash): reads the text once, without parsing the grammar. It
/// knows enough not to paint what is in quotes, in a comment or in a here-document as code.
public enum Highlighter {
    static let keywords: Set<String> = [
        "if", "then", "elif", "else", "fi", "for", "while", "until", "do", "done", "case", "esac",
        "in", "function", "select", "time", "!", "[[", "]]", "{", "}",
    ]
    static let builtins: Set<String> = [
        "echo", "printf", "read", "local", "export", "declare", "typeset", "readonly", "set", "unset",
        "shift", "return", "exit", "cd", "pwd", "test", "[", "source", ".", "alias", "trap", "eval",
        "exec", "getopts", "let", "true", "false", "break", "continue", "wait", "type", "command",
        "builtin", "shopt", "mapfile", "readarray", "umask", "jobs", "kill", ":",
    ]

    public static func shell(_ text: String) -> [HighlightSpan] {
        var lexer = Lexer(text)
        return lexer.run()
    }

    static func isWordChar(_ c: UInt16) -> Bool {
        // Everything that isn't a space or a shell metacharacter.
        !(c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || "|&;<>()`'\"$".utf16.contains(c))
    }

    static func isNameStart(_ c: UInt16) -> Bool {
        (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F
    }

    static func isNamePart(_ c: UInt16) -> Bool { isNameStart(c) || (c >= 0x30 && c <= 0x39) }

    private struct Lexer {
        let u: [UInt16]
        var i = 0
        var spans: [HighlightSpan] = []
        /// The next name is a command: start of line, after `;`, `|`, `&&`, `then`…
        var commandPosition = true
        /// The two previous words, to recognize the `in` of `for x in` and `case x in`.
        var recent: [String] = []
        /// Here-documents opened on this line, which start on the next: the delimiter and whether
        /// `<<-` strips the tabs.
        var pendingHeredocs: [(delimiter: String, stripsTabs: Bool)] = []

        init(_ text: String) { u = Array(text.utf16) }

        func at(_ j: Int) -> UInt16 { j >= 0 && j < u.count ? u[j] : 0 }

        mutating func add(_ start: Int, _ end: Int, _ kind: HighlightKind) {
            guard end > start else { return }
            spans.append(HighlightSpan(range: NSRange(location: start, length: end - start), kind: kind))
        }

        func text(_ start: Int, _ end: Int) -> String {
            String(utf16CodeUnits: Array(u[start..<end]), count: end - start)
        }

        mutating func run() -> [HighlightSpan] {
            while i < u.count { step() }
            return spans
        }

        mutating func step() {
            let c = u[i]
            let start = i
            if c == 0x0A {
                i += 1
                commandPosition = true
                recent = []
                if !pendingHeredocs.isEmpty { heredocBodies() }
                return
            }
            if c == 0x20 || c == 0x09 || c == 0x0D { i += 1; return }
            if c == 0x5C { i = min(u.count, i + 2); return }   // \x, including line continuation
            if c == 0x23, wordStartsAt(i) {                     // #
                while i < u.count, u[i] != 0x0A { i += 1 }
                add(start, i, .comment)
                return
            }
            if c == 0x27 {                                       // '...'
                i += 1
                while i < u.count, u[i] != 0x27 { i += 1 }
                i = min(u.count, i + 1)
                add(start, i, .string)
                endWord()
                return
            }
            if c == 0x22 { doubleQuoted(); endWord(); return }  // "..."
            if c == 0x24 { dollar(); endWord(); return }         // $
            if c == 0x60 { add(start, i + 1, .op); i += 1; commandPosition = true; return } // `
            if c == 0x3C, at(i + 1) == 0x3C, at(i + 2) != 0x3C {
                heredocStart()
                return
            }
            if "|&;<>()".utf16.contains(c) {
                operatorAt()
                return
            }
            word()
        }

        func wordStartsAt(_ j: Int) -> Bool {
            j == 0 || !isWordChar(at(j - 1)) || at(j - 1) == 0x24
        }

        mutating func endWord() {
            commandPosition = false
        }

        mutating func operatorAt() {
            let start = i
            let c = u[i]
            i += 1
            // Pairs and triples: ||, &&, ;;, >>, &>, >&, <(, >(, |&
            while i < u.count, "|&;<>".utf16.contains(u[i]), i - start < 3 { i += 1 }
            if c == 0x3C || c == 0x3E, at(i) == 0x28 { i += 1 }
            let op = text(start, i)
            add(start, i, .op)
            // A new command follows a separator; a file name follows a redirection.
            if op.contains("|") || op.contains(";") || op.contains("&&") || op == "&" || op == "(" || op == "$(" {
                commandPosition = true
                recent = []
            } else if op == ")" {
                commandPosition = false
            }
        }

        /// `"..."`: the text is a string, but `$nome`, `${...}` and `$(...)` inside it are painted.
        mutating func doubleQuoted() {
            var segment = i
            i += 1
            while i < u.count, u[i] != 0x22 {
                if u[i] == 0x5C { i = min(u.count, i + 2); continue }
                if u[i] == 0x24, isNameStart(at(i + 1)) || at(i + 1) == 0x7B || at(i + 1) == 0x28
                    || "0123456789@#?$!*-".utf16.contains(at(i + 1)) {
                    add(segment, i, .string)
                    let saved = commandPosition
                    dollar()
                    commandPosition = saved
                    segment = i
                    continue
                }
                i += 1
            }
            i = min(u.count, i + 1)
            add(segment, i, .string)
        }

        /// `$nome`, `${...}`, `$(...)`, `$((...))`, `$'...'` and the special ones (`$1`, `$@`, `$?`).
        mutating func dollar() {
            let start = i
            let next = at(i + 1)
            if next == 0x7B {                                    // ${...}
                var depth = 0
                i += 1
                while i < u.count {
                    if u[i] == 0x7B { depth += 1 }
                    if u[i] == 0x7D { depth -= 1; if depth == 0 { i += 1; break } }
                    if u[i] == 0x0A { break }
                    i += 1
                }
                add(start, i, .variable)
            } else if next == 0x28 {                             // $( or $((
                i += at(i + 2) == 0x28 ? 3 : 2
                add(start, i, .op)
                commandPosition = true
                recent = []
                substitution(arithmetic: text(start, i) == "$((")
            } else if next == 0x27 {                             // $'...'
                i += 2
                while i < u.count, u[i] != 0x27 {
                    if u[i] == 0x5C { i += 1 }
                    i += 1
                }
                i = min(u.count, i + 1)
                add(start, i, .string)
            } else if isNameStart(next) {
                i += 1
                while i < u.count, isNamePart(u[i]) { i += 1 }
                add(start, i, .variable)
            } else if "0123456789@#?$!*-".utf16.contains(next) {
                i += 2
                add(start, i, .variable)
            } else {
                i += 1
            }
        }

        /// The content of `$(...)` is code: normal highlighting goes on until the closing `)`.
        mutating func substitution(arithmetic: Bool) {
            var depth = 1
            while i < u.count, depth > 0 {
                let c = u[i]
                if c == 0x29 {
                    depth -= 1
                    if depth == 0 {
                        let start = i
                        i += arithmetic && at(i + 1) == 0x29 ? 2 : 1
                        add(start, i, .op)
                        return
                    }
                    add(i, i + 1, .op)
                    i += 1
                    continue
                }
                if c == 0x28 { depth += 1; add(i, i + 1, .op); i += 1; continue }
                if arithmetic {
                    if c >= 0x30 && c <= 0x39 {
                        let start = i
                        while i < u.count, isNamePart(u[i]) { i += 1 }
                        add(start, i, .number)
                    } else if isNameStart(c) {
                        let start = i
                        while i < u.count, isNamePart(u[i]) { i += 1 }
                        add(start, i, .variable)
                    } else if c == 0x24 {
                        dollar()
                    } else {
                        if c != 0x20 { add(i, i + 1, .op) }
                        i += 1
                    }
                    continue
                }
                step()
            }
        }

        /// `<<FIM`, `<<'FIM'`, `<<-FIM`: the body starts on the next line and runs to the line that
        /// is just the delimiter.
        mutating func heredocStart() {
            let start = i
            i += 2
            let stripsTabs = at(i) == 0x2D
            if stripsTabs { i += 1 }
            add(start, i, .op)
            while i < u.count, u[i] == 0x20 || u[i] == 0x09 { i += 1 }
            let wordStart = i
            var delimiter = ""
            while i < u.count, u[i] != 0x20, u[i] != 0x09, u[i] != 0x0A, !"|&;<>()".utf16.contains(u[i]) {
                if u[i] != 0x27, u[i] != 0x22, u[i] != 0x5C { delimiter.append(Character(UnicodeScalar(u[i]) ?? " ")) }
                i += 1
            }
            add(wordStart, i, .string)
            if !delimiter.isEmpty { pendingHeredocs.append((delimiter, stripsTabs)) }
            commandPosition = false
        }

        mutating func heredocBodies() {
            for doc in pendingHeredocs {
                let bodyStart = i
                while i < u.count {
                    var end = i
                    while end < u.count, u[end] != 0x0A { end += 1 }
                    var line = text(i, end)
                    if doc.stripsTabs { line = String(line.drop { $0 == "\t" }) }
                    if line == doc.delimiter {
                        add(bodyStart, i, .string)
                        add(i, end, .string)
                        i = min(u.count, end + 1)
                        break
                    }
                    i = min(u.count, end + 1)
                    if i == u.count { add(bodyStart, i, .string) }
                }
            }
            pendingHeredocs = []
        }

        mutating func word() {
            let start = i
            while i < u.count, isWordChar(u[i]) {
                i = min(u.count, i + (u[i] == 0x5C ? 2 : 1))
            }
            if i == start { i += 1; return }
            let word = text(start, i)
            defer {
                recent.append(word)
                if recent.count > 3 { recent.removeFirst() }
            }
            // `nome=valor` before the command: the name is a variable and the command is still to come.
            if commandPosition, let eq = word.firstIndex(of: "="), eq != word.startIndex,
               word[..<eq].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "+" || $0 == "[" || $0 == "]" }),
               let first = word.utf16.first, isNameStart(first) {
                let nameLength = word[..<eq].utf16.count
                add(start, start + nameLength, .variable)
                add(start + nameLength, start + nameLength + 1, .op)
                if i < u.count, u[i] == 0x28 {
                    // An array: nome=( ... ).
                    add(i, i + 1, .op)
                    i += 1
                }
                return
            }
            if commandPosition {
                if keywords.contains(word) {
                    add(start, i, .keyword)
                    // Another command follows `if`, `then`, `do`, `!`…; not after `fi`/`done`.
                    commandPosition = !["fi", "done", "esac", "}", "]]", "for", "case", "select", "function"].contains(word)
                    return
                }
                add(start, i, builtins.contains(word) ? .builtin : .command)
                commandPosition = false
                return
            }
            if word == "in", recent.count >= 2, ["for", "case", "select"].contains(recent[recent.count - 2]) {
                add(start, i, .keyword)
                return
            }
            if word == "do" || word == "then" {
                add(start, i, .keyword)
                commandPosition = true
                return
            }
            if word == "]]" || word == "]" {
                add(start, i, word == "]]" ? .keyword : .builtin)
                return
            }
            if word.hasPrefix("-"), word.count > 1, word != "--" {
                add(start, i, .option)
            } else if word.allSatisfy(\.isNumber) {
                add(start, i, .number)
            }
        }
    }
}
