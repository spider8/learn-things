import Foundation

/// Um símbolo do TypeScript. Os comentários ficam fora da lista, guardados em `TSTokens.comments`.
struct TSToken: Sendable {
    enum Kind { case word, number, string, regex, mark }

    let kind: Kind
    let text: String
    /// Posições em UTF-16, como as do editor.
    let start: Int
    let end: Int
    let startsLine: Bool

    func isMark(_ s: String) -> Bool { kind == .mark && text == s }
    func isWord(_ s: String) -> Bool { kind == .word && text == s }
}

/// O texto separado em símbolos, com o par de cada parêntese, colchete e chave. Aceita código
/// pela metade: é nele que o aluno pede ajuda.
struct TSTokens: @unchecked Sendable {
    let text: NSString
    private(set) var all: [TSToken] = []
    /// Comentários, textos e RegExps: dentro deles não há o que sugerir.
    private(set) var comments: [NSRange] = []
    private(set) var literals: [NSRange] = []
    /// O índice de quem fecha cada símbolo que abre, e vice-versa; sem par, o fim do arquivo.
    private(set) var pair: [Int]
    /// O índice do `(`, `[` ou `{` em volta de cada símbolo; -1 no topo.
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
        // A profundidade das chaves de cada `${` aberto: a que o fecha devolve ao texto do template.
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
        // Do começo de um template, ou do `}` que fecha um `${`, até o próximo `${` ou o fim.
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
            // `a?.5:b` é um ternário, e não acesso opcional.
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
                // Quem ficou aberto lá dentro não tem par: o aluno ainda não o fechou.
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

    /// O texto entre dois símbolos, numa linha só.
    func slice(_ range: Range<Int>) -> String {
        guard let first = self[range.lowerBound], let last = self[range.upperBound - 1], first.start < last.end else { return "" }
        return text.substring(with: NSRange(location: first.start, length: last.end - first.start))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    /// Onde acaba a expressão que começa em `i`: numa vírgula, num ponto e vírgula, em quem fecha o
    /// que está em volta, ou numa linha nova que não a continua.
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

    /// Em `new Map<string, number>()`, o `(` depois dos tipos; nil quando o `<` é uma comparação.
    func callAfterTypeArguments(at open: Int) -> Int? {
        var parser = TSParser(self, at: open)
        return !parser.arguments().isEmpty && isMark(parser.i, "(") ? parser.i : nil
    }

    func opens(_ i: Int) -> Bool { self[i].map { $0.kind == .mark && ["(", "[", "{", "${"].contains($0.text) } ?? false }

    /// O símbolo pode ser o último de um valor.
    func endsExpression(_ i: Int) -> Bool {
        guard let token = self[i] else { return false }
        return switch token.kind {
        case .word: !Self.operators.contains(token.text)
        // O `!` só fecha um valor quando vem depois de um: em `!lista` ele nega.
        case .mark: token.text == "!" ? !token.startsLine && endsExpression(i - 1) : [")", "]", "}", "++", "--"].contains(token.text)
        default: true
        }
    }

    static let operators: Set<String> = [
        "return", "typeof", "case", "of", "in", "new", "await", "yield", "throw", "delete", "void", "else", "do", "instanceof", "as",
        "if", "for", "while", "switch", "catch", "const", "let", "var", "extends",
    ]
}
