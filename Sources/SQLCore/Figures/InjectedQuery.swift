import Foundation

/// O texto que a concatenação monta com o termo buscado, e o que o parser entende dele (capítulo 13).
public struct InjectedQuery: Sendable {
    public indirect enum Node: Equatable, Sendable {
        /// Um operador com os operandos. `added`: veio do termo, não do programa.
        case operation(String, [Node], added: Bool)
        case leaf(String, added: Bool)
    }

    public enum Reading: Equatable, Sendable {
        /// - extra: os comandos depois do primeiro `;`.
        case parsed(Node, extra: [String])
        case syntaxError(near: String)
    }

    public static let before = "SELECT * FROM clientes WHERE nome = '", after = "'"
    public let term: String
    public let reading: Reading

    public init(_ term: String) {
        self.term = term
        var parser = Parser(Self.before + term + Self.after, user: Self.before.count..<(Self.before.count + term.count))
        do { reading = try parser.statement() } catch { reading = .syntaxError(near: (error as? Unexpected)?.near ?? "") }
    }

    public var sql: String { Self.before + term + Self.after }

    /// O comando que o programa queria: `nome` comparado com um valor, e mais nada.
    public var isComparison: Bool {
        guard case .parsed(.operation("=", let operands, added: false), extra: []) = reading, case .leaf = operands[1] else { return false }
        return true
    }

    fileprivate struct Unexpected: Error { let near: String }

    private struct Token {
        enum Kind { case word, value, symbol, broken }
        let kind: Kind
        let text: String
        let range: Range<Int>
    }

    /// Só a parte da gramática que cabe num `WHERE` curto: `OR`, `AND`, `NOT`, comparações e parênteses.
    private struct Parser {
        private let text: [Character]
        private let user: Range<Int>
        private var at = 0
        private var ahead: Token?

        init(_ sql: String, user: Range<Int>) {
            text = Array(sql)
            self.user = user
            // O começo é do programa, e já se sabe o que diz.
            at = "SELECT * FROM clientes WHERE ".count
            ahead = next()
        }

        private mutating func next() -> Token? {
            while at < text.count {
                if text[at].isWhitespace { at += 1 } else if text[at] == "-", at + 1 < text.count, text[at + 1] == "-" {
                    while at < text.count, !text[at].isNewline { at += 1 }
                } else { break }
            }
            guard at < text.count else { return nil }
            let start = at
            func token(_ kind: Token.Kind) -> Token { Token(kind: kind, text: String(text[start..<at]), range: start..<at) }
            if text[at] == "'" {
                at += 1
                while at < text.count {
                    if text[at] == "'" {
                        if at + 1 < text.count, text[at + 1] == "'" { at += 2; continue }
                        at += 1
                        return token(.value)
                    }
                    at += 1
                }
                return token(.broken)
            }
            if text[at].isNumber {
                while at < text.count, text[at].isNumber || text[at] == "." { at += 1 }
                return token(.value)
            }
            if text[at].isLetter || text[at] == "_" {
                while at < text.count, text[at].isLetter || text[at].isNumber || text[at] == "_" { at += 1 }
                return token(.word)
            }
            at += 1
            if at < text.count, ["<>", "<=", ">=", "!="].contains(String(text[start...at])) { at += 1 }
            return token(.symbol)
        }

        private func added(_ token: Token) -> Bool { token.range.overlaps(user) }

        private mutating func take() throws -> Token {
            guard let token = ahead, token.kind != .broken else { throw Unexpected(near: ahead?.text ?? "") }
            ahead = next()
            return token
        }

        private func isWord(_ word: String) -> Bool { ahead?.kind == .word && ahead?.text.uppercased() == word }

        mutating func statement() throws -> Reading {
            let tree = try either()
            var extra: [String] = []
            while let token = ahead {
                guard token.text == ";" else { throw Unexpected(near: token.text) }
                _ = try take()
                guard let first = ahead else { break }
                guard first.kind == .word else {
                    if first.text == ";" { continue }
                    throw Unexpected(near: first.text)
                }
                var end = first.range.upperBound
                while let token = ahead, token.text != ";" { end = token.range.upperBound; _ = try take() }
                extra.append(String(text[first.range.lowerBound..<end]))
            }
            return .parsed(tree, extra: extra)
        }

        private mutating func either() throws -> Node { try joined("OR") { try $0.both() } }
        private mutating func both() throws -> Node { try joined("AND") { try $0.negation() } }

        private mutating func joined(_ word: String, _ operand: (inout Parser) throws -> Node) throws -> Node {
            var node = try operand(&self)
            while isWord(word) {
                let mark = added(try take())
                node = .operation(word, [node, try operand(&self)], added: mark)
            }
            return node
        }

        private mutating func negation() throws -> Node {
            guard isWord("NOT") else { return try comparison() }
            let mark = added(try take())
            return .operation("NOT", [try negation()], added: mark)
        }

        private mutating func comparison() throws -> Node {
            let left = try primary()
            guard let token = ahead, token.kind == .symbol, ["=", "<", ">", "<>", "<=", ">=", "!="].contains(token.text) else { return left }
            let mark = added(try take())
            return .operation(token.text, [left, try primary()], added: mark)
        }

        private mutating func primary() throws -> Node {
            let token = try take()
            switch token.kind {
            case .value: return .leaf(token.text, added: added(token))
            case .word where !["OR", "AND", "NOT", "SELECT", "UNION", "WHERE", "FROM"].contains(token.text.uppercased()): return .leaf(token.text, added: added(token))
            case .symbol where token.text == "(":
                let inside = try either()
                guard ahead?.text == ")" else { throw Unexpected(near: ahead?.text ?? "") }
                _ = try take()
                return inside
            default: throw Unexpected(near: token.text)
            }
        }
    }
}
