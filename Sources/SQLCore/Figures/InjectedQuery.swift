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
        /// Outra consulta colada com `UNION`, `INTERSECT` ou `EXCEPT`: a operação e o texto dela.
        case combined(Node, with: String, query: String, extra: [String])
        case syntaxError(near: String)
        /// SQL que a figura não sabe ler a partir daqui: pode ser válido ou não.
        case unread(from: String)
    }

    public static let before = "SELECT * FROM customers WHERE name = '", after = "'"
    public let term: String
    public let reading: Reading

    public init(_ term: String) {
        self.term = term
        var parser = Parser(Self.before + term + Self.after, user: Self.before.count..<(Self.before.count + term.count))
        // Comentário em bloco, `$`, aspas duplas e barra mudam onde uma string termina.
        if let odd = ["/*", "$", "\"", "\\"].first(where: term.contains) {
            reading = .unread(from: odd)
            return
        }
        do { reading = try parser.statement() } catch {
            let near = (error as? Unexpected)?.near ?? ""
            reading = if error is Beyond { parser.openString().map { .syntaxError(near: $0) } ?? .unread(from: near) } else { .syntaxError(near: near) }
        }
    }

    public var sql: String { Self.before + term + Self.after }

    /// O comando que o programa queria: `name` comparado com um valor, e mais nada.
    public var isComparison: Bool {
        guard case .parsed(.operation("=", let operands, added: false), extra: []) = reading, case .leaf = operands[1] else { return false }
        return true
    }

    /// O valor que o comando colado procura, quando não é o texto inteiro que a pessoa digitou:
    /// a aspa fechou a string antes, ou duas aspas viraram uma.
    public var searchedInstead: String? {
        guard isComparison, case .parsed(.operation(_, let operands, _), _) = reading, case .leaf(let value, _) = operands[1] else { return nil }
        return value == "'\(term)'" && !term.contains("'") ? nil : value
    }

    private class Unexpected: Error, @unchecked Sendable { let near: String; init(near: String) { self.near = near } }
    /// O que sobra depende de uma parte da gramática que não está aqui.
    private final class Beyond: Unexpected, @unchecked Sendable {}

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
            at = "SELECT * FROM customers WHERE ".count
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

        /// Uma aspa que nunca fecha é erro de sintaxe em qualquer gramática.
        func openString() -> String? {
            var rest = self
            rest.at = "SELECT * FROM customers WHERE ".count
            while let token = rest.next() { if token.kind == .broken { return token.text } }
            return nil
        }

        private static let commands: Set<String> = [
            "SELECT", "INSERT", "UPDATE", "DELETE", "MERGE", "WITH", "VALUES", "TABLE", "DROP", "TRUNCATE", "ALTER", "CREATE", "GRANT", "REVOKE", "COPY",
            "SET", "RESET", "SHOW", "CALL", "DO", "BEGIN", "START", "COMMIT", "END", "ROLLBACK", "ABORT", "SAVEPOINT", "RELEASE", "LOCK", "VACUUM", "ANALYZE",
            "EXPLAIN", "PREPARE", "EXECUTE", "DEALLOCATE", "DECLARE", "FETCH", "MOVE", "CLOSE", "LISTEN", "NOTIFY", "UNLISTEN", "COMMENT", "REINDEX", "CLUSTER", "REFRESH",
            "CHECKPOINT", "DISCARD", "REASSIGN", "SECURITY", "IMPORT", "LOAD",
        ]
        /// O que pode vir depois de um valor num `WHERE`, além do que a figura lê.
        private static let continuations: Set<String> = [
            "ORDER", "GROUP", "HAVING", "LIMIT", "OFFSET", "FETCH", "FOR", "WINDOW", "LIKE", "ILIKE", "SIMILAR", "IN", "BETWEEN", "IS", "ISNULL", "NOTNULL", "NOT", "COLLATE", "AT", "OPERATOR", "OVERLAPS",
        ]

        /// O que sobrou não cabe aqui. Uma palavra ou um valor solto é erro em qualquer SQL; o resto pode não ser.
        private func stuck(_ token: Token) -> Unexpected {
            let could = token.kind == .symbol ? ![")", ",", ";"].contains(token.text) : token.kind == .word && Self.continuations.contains(token.text.uppercased())
            return could ? Beyond(near: token.text) : Unexpected(near: token.text)
        }

        mutating func statement() throws -> Reading {
            let tree = try either()
            guard isWord("UNION") || isWord("INTERSECT") || isWord("EXCEPT") else { return .parsed(tree, extra: try others()) }
            var operation = try take().text.uppercased()
            if isWord("ALL") || isWord("DISTINCT") { operation += " " + (try take().text.uppercased()) }
            guard let first = ahead else { throw Unexpected(near: "") }
            guard isWord("SELECT") || isWord("VALUES") || isWord("TABLE") else { throw first.text == "(" ? Beyond(near: first.text) : Unexpected(near: first.text) }
            let query = try upToSemicolon(from: first)
            // Sozinho, o verbo não é uma consulta que a figura saiba completar.
            guard query.contains(where: \.isWhitespace) else { throw Beyond(near: first.text) }
            return .combined(tree, with: operation, query: query, extra: try others())
        }

        private mutating func upToSemicolon(from first: Token) throws -> String {
            var end = first.range.upperBound
            while let token = ahead, token.text != ";" { end = token.range.upperBound; _ = try take() }
            return String(text[first.range.lowerBound..<end])
        }

        /// Os comandos depois do primeiro `;`.
        private mutating func others() throws -> [String] {
            var extra: [String] = []
            while let token = ahead {
                guard token.text == ";" else { throw stuck(token) }
                _ = try take()
                guard let first = ahead else { break }
                if first.text == ";" { continue }
                guard first.kind == .word, Self.commands.contains(first.text.uppercased()) else {
                    throw first.text == "(" ? Beyond(near: first.text) : Unexpected(near: first.text)
                }
                extra.append(try upToSemicolon(from: first))
            }
            return extra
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
            case .word where !["OR", "AND", "NOT", "SELECT", "UNION", "WHERE", "FROM"].contains(token.text.uppercased()):
                // Uma função, um EXISTS (…), um CASE ou um date '…'.
                if ahead?.text == "(" || ahead?.kind == .value || token.text.uppercased() == "CASE" { throw Beyond(near: token.text) }
                return .leaf(token.text, added: added(token))
            case .symbol where token.text == "(":
                if isWord("SELECT") || isWord("VALUES") || isWord("WITH") { throw Beyond(near: ahead!.text) }
                let inside = try either()
                guard let close = ahead else { throw Unexpected(near: "") }
                guard close.text == ")" else { throw stuck(close) }
                _ = try take()
                return inside
            case .symbol where !["=", "<", ">", "<>", "<=", ">=", "!=", ")", ",", ";", "."].contains(token.text): throw Beyond(near: token.text)
            default: throw Unexpected(near: token.text)
            }
        }
    }
}
