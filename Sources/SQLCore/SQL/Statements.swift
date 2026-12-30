import Foundation
import LearnCore

/// Um comando do script: o texto sem comentários nas pontas e onde ele começa (em caracteres
/// UTF-16, para casar com NSString e com o editor).
public struct Statement: Hashable, Sendable {
    public let text: String
    public let start: Int
    public let end: Int
}

/// Divisão em comandos e a classificação que o executor precisa. Porta fiel do núcleo do
/// Playground de SQL: respeita aspas, E'…', identificadores com aspas, dollar quotes,
/// comentários aninhados e BEGIN ATOMIC … END.
public enum SQLText {
    public static func split(_ sql: String) -> [Statement] {
        let s = Array(sql.utf16)
        let n = s.count
        var out: [Statement] = []
        var i = 0, start = 0, atomic = 0, caseDepth = 0

        func ch(_ k: Int) -> UInt16 { k >= 0 && k < n ? s[k] : 0 }
        func isWordStart(_ c: UInt16) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 }
        func isWord(_ c: UInt16) -> Bool { isWordStart(c) || (c >= 48 && c <= 57) }

        func push(_ end: Int) {
            let raw = String(utf16CodeUnits: Array(s[start..<end]), count: end - start)
            let text = stripEdges(raw)
            guard !text.isEmpty else { return }
            out.append(Statement(text: text, start: start + leadingSkip(raw), end: end))
        }

        while i < n {
            let c = s[i], d = ch(i + 1)
            if c == 45, d == 45 { while i < n, s[i] != 10 { i += 1 }; continue } // --
            if c == 47, d == 42 { // /*
                var depth = 1
                i += 2
                while i < n, depth > 0 {
                    if s[i] == 47, ch(i + 1) == 42 { depth += 1; i += 2 }
                    else if s[i] == 42, ch(i + 1) == 47 { depth -= 1; i += 2 }
                    else { i += 1 }
                }
                continue
            }
            if c == 39 { // '
                let prev = ch(i - 1)
                let escaped = (prev == 69 || prev == 101) && !isWord(ch(i - 2))
                i += 1
                while i < n {
                    if escaped, s[i] == 92 { i += 2; continue }
                    if s[i] == 39 { if ch(i + 1) == 39 { i += 2; continue }; i += 1; break }
                    i += 1
                }
                continue
            }
            if c == 34 { // "
                i += 1
                while i < n { if s[i] == 34 { if ch(i + 1) == 34 { i += 2; continue }; i += 1; break }; i += 1 }
                continue
            }
            if c == 36, !isWord(ch(i - 1)) { // $tag$
                var j = i + 1
                if isWordStart(ch(j)) { while j < n, isWord(s[j]) { j += 1 } }
                if ch(j) == 36 {
                    let tag = Array(s[i...j])
                    var k = j + 1
                    var found = -1
                    while k + tag.count <= n {
                        if s[k] == 36, Array(s[k..<(k + tag.count)]) == tag { found = k; break }
                        k += 1
                    }
                    i = found == -1 ? n : found + tag.count
                    continue
                }
            }
            if isWordStart(c), !isWord(ch(i - 1)), ch(i - 1) != 36 {
                var j = i
                while j < n, isWord(s[j]) || s[j] == 36 { j += 1 }
                let w = String(utf16CodeUnits: Array(s[i..<j]), count: j - i).lowercased()
                if w == "begin" {
                    var k = j
                    while k < n, s[k] == 32 || s[k] == 10 || s[k] == 9 || s[k] == 13 { k += 1 }
                    if k > j, k + 6 <= n, String(utf16CodeUnits: Array(s[k..<(k + 6)]), count: 6).lowercased() == "atomic", !isWord(ch(k + 6)) {
                        atomic += 1
                    }
                } else if atomic > 0, w == "case" {
                    caseDepth += 1
                } else if atomic > 0, w == "end" {
                    if caseDepth > 0 { caseDepth -= 1 } else { atomic -= 1 }
                }
                i = j
                continue
            }
            if c == 59, atomic == 0 { push(i); i += 1; start = i; continue }
            i += 1
        }
        push(n)
        return out
    }

    /// Quantas unidades UTF-16 do começo de `raw` foram cortadas por `stripEdges`.
    private static func leadingSkip(_ raw: String) -> Int {
        raw.unicodeScalars.prefix(leadingTrivia(Array(raw.unicodeScalars))).reduce(0) { $0 + UTF16.width($1) }
    }

    /// Quantos caracteres de espaço e comentário vêm antes do comando.
    private static func leadingTrivia(_ s: [Unicode.Scalar]) -> Int {
        var i = 0
        while i < s.count {
            let next = i + 1 < s.count ? s[i + 1] : nil
            if s[i].properties.isWhitespace { i += 1 }
            else if s[i] == "-", next == "-" { while i < s.count, s[i] != "\n" { i += 1 } }
            else if s[i] == "/", next == "*" { i = SQLWords.endOfComment(s, from: i) }
            else { break }
        }
        return i
    }

    /// Tira espaços e comentários do começo, e espaços do fim.
    public static func stripEdges(_ s: String) -> String {
        let scalars = Array(s.unicodeScalars)
        var kept = scalars[leadingTrivia(scalars)...]
        while let last = kept.last, last.properties.isWhitespace { kept.removeLast() }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: kept)
        return String(out)
    }

    /// As primeiras palavras do comando, em maiúsculas ("SELECT", "CREATE INDEX").
    public static func leadingWords(_ text: String, count: Int = 3) -> String {
        let t = text.drop { $0.isWhitespace || $0 == "(" }
        return t.split(whereSeparator: { $0.isWhitespace }).prefix(count).joined(separator: " ").uppercased()
    }

    /// O começo do comando como foi escrito, numa linha só, para dizer qual deles falhou.
    public static func excerpt(_ text: String, limit: Int = 40) -> String {
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard line.count > limit else { return line }
        let cut = line.prefix(limit)
        return (cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut) + "…"
    }

    private static let sqlVerbs: Set<String> = [
        "abort", "alter", "analyze", "begin", "call", "checkpoint", "close", "cluster", "comment", "commit", "copy", "create", "deallocate",
        "declare", "delete", "discard", "do", "drop", "end", "execute", "explain", "fetch", "grant", "import", "insert", "listen", "load", "lock",
        "merge", "move", "notify", "prepare", "reassign", "refresh", "reindex", "release", "reset", "revoke", "rollback", "savepoint", "security",
        "select", "set", "show", "start", "table", "truncate", "unlisten", "update", "vacuum", "values", "with",
    ]

    /// Se o texto começa como SQL. Num exercício aberto a resposta pode ser uma frase, e ela não é um
    /// comando com erro de sintaxe.
    public static func looksLikeSQL(_ text: String) -> Bool {
        let word = stripEdges(text).drop { $0 == "(" || $0.isWhitespace }.prefix { $0.isLetter }
        return sqlVerbs.contains(word.lowercased())
    }

    private static let noTx: [NSRegularExpression] = [
        #"^VACUUM\b"#, #"^CREATE\s+(UNIQUE\s+)?INDEX\s+CONCURRENTLY\b"#, #"^DROP\s+INDEX\s+CONCURRENTLY\b"#,
        #"^REINDEX\b[\s\S]*\bCONCURRENTLY\b"#, #"^(CREATE|DROP)\s+(DATABASE|TABLESPACE|SUBSCRIPTION)\b"#, #"^ALTER\s+SYSTEM\b"#, #"^CALL\b"#, #"^(COMMIT|ROLLBACK)\s+PREPARED\b"#,
        #"^REINDEX\s*(\([^)]*\)\s*)?(SCHEMA|DATABASE|SYSTEM)\b"#, #"^ALTER\s+DATABASE\b[\s\S]*\bSET\s+TABLESPACE\b"#,
        #"^ALTER\s+TABLE\b[\s\S]*\bDETACH\s+PARTITION\b[\s\S]*\bCONCURRENTLY\b"#,
        #"^DO\b[\s\S]*\b(COMMIT|ROLLBACK)(\s+AND\s+(NO\s+)?CHAIN)?\s*;"#,
    ].map { try! NSRegularExpression(pattern: $0, options: .caseInsensitive) }
    private static let queryish = try! NSRegularExpression(pattern: #"^(WITH|SELECT|VALUES|TABLE|\()"#, options: .caseInsensitive)
    private static let explainable = try! NSRegularExpression(pattern: #"^((WITH|SELECT|VALUES|TABLE|INSERT|UPDATE|DELETE|MERGE)\b|\()"#, options: .caseInsensitive)

    private static let showsRows = try! NSRegularExpression(pattern: #"^(SHOW|EXPLAIN|EXECUTE|FETCH)\b"#, options: .caseInsensitive)

    private static func matches(_ re: NSRegularExpression, _ text: String) -> Bool {
        let t = String(text.drop { $0.isWhitespace })
        return re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
    }

    /// Abre ou fecha uma transação inteira. Os savepoints e o SET TRANSACTION, que agem dentro dela, não contam.
    public static func isTxControl(_ text: String) -> Bool {
        switch TransactionCommand(text) {
        case .begin, .commit, .rollback, .prepare, .finishPrepared: true
        case .savepoint, .release, .rollbackTo, .setTransaction, nil: false
        }
    }

    /// Um ROLLBACK da transação inteira; o `ROLLBACK TO` de um savepoint não conta.
    static func undoesTx(_ text: String) -> Bool {
        if case .rollback = TransactionCommand(text) { true } else { false }
    }

    public static func needsNoTx(_ text: String) -> Bool { let plain = withoutComments(text); return noTx.contains { matches($0, plain) } }
    public static func isQueryish(_ text: String) -> Bool { matches(queryish, text) }
    public static func isExplainable(_ text: String) -> Bool { matches(explainable, text) }

    /// O comando que o Explicar mede: a última consulta ou escrita, se depois dela só vêm comandos que
    /// mostram algo (SHOW, EXPLAIN…) ou controlam a transação. Um DDL no fim ficaria sem medir.
    public static func explainTarget(_ statements: [Statement]) -> Int? {
        guard let i = statements.lastIndex(where: { isExplainable($0.text) }) else { return nil }
        return statements[(i + 1)...].allSatisfy { isTxControl($0.text) || matches(showsRows, $0.text) } ? i : nil
    }

    /// O script controla a própria transação, ou tem um comando que não roda dentro de uma.
    public static func runsAsWritten(_ statements: [Statement]) -> Bool {
        statements.contains { isTxControl($0.text) || needsNoTx($0.text) }
    }

    /// Um comentário no meio (`CREATE INDEX /* já */ CONCURRENTLY`) não esconde o comando.
    private static func withoutComments(_ text: String) -> String {
        text.contains("--") || text.contains("/*") ? code(text) : text
    }

    /// Tira comentários, para os testes de padrão (forbid, armadilhas).
    public static func stripComments(_ s: String) -> String {
        s.replacingOccurrences(of: #"--[^\n]*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"/\*[\s\S]*?\*/"#, with: "", options: .regularExpression)
    }

    /// Tira os comentários `--` e deixa as outras linhas como estão. Um `--` dentro de aspas fica.
    public static func withoutLineComments(_ sql: String) -> String {
        sql.components(separatedBy: "\n").compactMap { line -> String? in
            var quoted = false
            for i in line.indices {
                if line[i] == "'" { quoted.toggle() }
                guard !quoted, line[i...].hasPrefix("--") else { continue }
                let kept = line[..<i].replacing(/\s+$/, with: "")
                return kept.isEmpty ? nil : String(kept)
            }
            return line
        }.joined(separator: "\n")
    }

    /// As expressões de `banned` que o SQL usa, fora de comentários e de textos entre aspas simples.
    /// `GROUP BY` casa com qualquer espaço no meio e em qualquer caixa, e `(SELECT` com `( select`.
    public static func used(_ banned: [String], in sql: String) -> [String] {
        let plain = code(sql).replacingOccurrences(of: #"'[^']*'"#, with: "''", options: .regularExpression)
        return banned.filter { phrase in
            let tokens = phrase.matches(of: /\w+|[^\w\s]+/).map { NSRegularExpression.escapedPattern(for: String($0.output)) }
            let start = phrase.first?.isLetter == true ? #"\b"# : "", end = phrase.last?.isLetter == true ? #"\b"# : ""
            return plain.range(of: start + tokens.joined(separator: #"\s*"#) + end, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    /// O código sem comentários e com cada sequência de espaços fora de literais virando um
    /// espaço só. Dois scripts com o mesmo `code` só diferem em comentários e diagramação: é o que
    /// garante que o SQL do inglês é o mesmo do português. O corpo entre `$$` conta como código.
    public static func code(_ sql: String) -> String {
        let s = Array(sql.unicodeScalars)
        var out = String.UnicodeScalarView()
        var i = 0
        var pendingSpace = false
        func emit(_ range: Range<Int>) {
            if pendingSpace, !out.isEmpty { out.append(" ") }
            pendingSpace = false
            out.append(contentsOf: s[range])
        }
        while i < s.count {
            let c = s[i]
            let next: Unicode.Scalar? = i + 1 < s.count ? s[i + 1] : nil
            if c.properties.isWhitespace { pendingSpace = true; i += 1; continue }
            if c == "-", next == "-" {
                while i < s.count, s[i] != "\n" { i += 1 }
                pendingSpace = true
                continue
            }
            if c == "/", next == "*" {
                var depth = 1
                i += 2
                while i < s.count, depth > 0 {
                    if s[i] == "/", i + 1 < s.count, s[i + 1] == "*" { depth += 1; i += 2 }
                    else if s[i] == "*", i + 1 < s.count, s[i + 1] == "/" { depth -= 1; i += 2 }
                    else { i += 1 }
                }
                pendingSpace = true
                continue
            }
            if c == "'" || c == "\"" {
                var j = i + 1
                while j < s.count {
                    if s[j] == c { if j + 1 < s.count, s[j + 1] == c { j += 2; continue }; j += 1; break }
                    j += 1
                }
                emit(i..<min(j, s.count))
                i = j
                continue
            }
            var j = i + 1
            while j < s.count, !s[j].properties.isWhitespace, s[j] != "'", s[j] != "\"",
                  !(s[j] == "-" && j + 1 < s.count && s[j + 1] == "-"),
                  !(s[j] == "/" && j + 1 < s.count && s[j + 1] == "*") { j += 1 }
            emit(i..<j)
            i = j
        }
        return String(out)
    }

    /// Linha e coluna (contando de 1) de um deslocamento UTF-16.
    public static func lineColumn(_ src: String, offset: Int) -> (line: Int, column: Int) {
        let ns = src as NSString
        let off = max(0, min(offset, ns.length))
        let prefix = ns.substring(to: off)
        let line = prefix.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        let lastBreak = (prefix as NSString).range(of: "\n", options: .backwards)
        let col = lastBreak.location == NSNotFound ? off + 1 : off - lastBreak.location
        return (line, col)
    }
}
