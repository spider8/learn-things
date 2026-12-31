import Foundation

/// The text that concatenation builds with the search term, and what the parser understands from it
/// (chapter 13).
public struct InjectedQuery: Sendable {
    public indirect enum Node: Equatable, Sendable {
        /// An operator with its operands. `added`: it came from the term, not from the program.
        case operation(String, [Node], added: Bool)
        case leaf(String, added: Bool)
    }

    public enum Reading: Equatable, Sendable {
        /// - extra: the statements after the first `;`.
        case parsed(Node, extra: [String])
        /// Another query glued on with `UNION`, `INTERSECT` or `EXCEPT`: the operation and its text.
        case combined(Node, with: String, query: String, extra: [String])
        case syntaxError(near: String)
        /// SQL the figure can't read from here on: it may or may not be valid.
        case unread(from: String)
    }

    public static let before = "SELECT * FROM customers WHERE name = '", after = "'"
    public let term: String
    public let reading: Reading

    public init(_ term: String) {
        self.term = term
        var parser = Parser(Self.before + term + Self.after, user: Self.before.count..<(Self.before.count + term.count))
        // Block comments, `$`, double quotes, and backslashes change where a string ends.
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

    /// The statement the program wanted: `name` compared with a value, and nothing else.
    public var isComparison: Bool {
        guard case .parsed(.operation("=", let operands, added: false), extra: []) = reading, case .leaf = operands[1] else { return false }
        return true
    }

    /// The value the glued statement searches for, when it is not the whole text the person typed:
    /// the quote closed the string early, or two quotes became one.
    public var searchedInstead: String? {
        guard isComparison, case .parsed(.operation(_, let operands, _), _) = reading, case .leaf(let value, _) = operands[1] else { return nil }
        return value == "'\(term)'" && !term.contains("'") ? nil : value
    }

    private class Unexpected: Error, @unchecked Sendable { let near: String; init(near: String) { self.near = near } }
    /// What is left depends on a part of the grammar that isn't here.
    private final class Beyond: Unexpected, @unchecked Sendable {}

    private struct Token {
        enum Kind { case word, value, symbol, broken }
        let kind: Kind
        let text: String
        let range: Range<Int>
    }

    /// Only the part of the grammar that fits in a short `WHERE`: `OR`, `AND`, `NOT`, comparisons,
    /// and parentheses.
    private struct Parser {
        private let text: [Character]
        private let user: Range<Int>
        private var at = 0
        private var ahead: Token?

        init(_ sql: String, user: Range<Int>) {
            text = Array(sql)
            self.user = user
            // The beginning is the program's, and what it says is already known.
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

        /// A quote that never closes is a syntax error in any grammar.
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
        /// What can come after a value in a `WHERE`, beyond what the figure reads.
        private static let continuations: Set<String> = [
            "ORDER", "GROUP", "HAVING", "LIMIT", "OFFSET", "FETCH", "FOR", "WINDOW", "LIKE", "ILIKE", "SIMILAR", "IN", "BETWEEN", "IS", "ISNULL", "NOTNULL", "NOT", "COLLATE", "AT", "OPERATOR", "OVERLAPS",
        ]

        /// What is left over doesn't fit here. A stray word or value is an error in any SQL; the
        /// rest may not be.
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
            // On its own, the verb is not a query the figure knows how to complete.
            guard query.contains(where: \.isWhitespace) else { throw Beyond(near: first.text) }
            return .combined(tree, with: operation, query: query, extra: try others())
        }

        private mutating func upToSemicolon(from first: Token) throws -> String {
            var end = first.range.upperBound
            while let token = ahead, token.text != ";" { end = token.range.upperBound; _ = try take() }
            return String(text[first.range.lowerBound..<end])
        }

        /// The statements after the first `;`.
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
                // A function, an EXISTS (…), a CASE, or a date '…'.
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
