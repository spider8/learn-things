import Foundation
import LearnCore

/// An expression on the right-hand side of an EBNF rule.
public indirect enum GrammarExpr: Hashable, Sendable {
    case terminal(String)
    case range(String, String)
    case nonterminal(String)
    /// `? texto livre ?`
    case special(String)
    case sequence([GrammarExpr])
    case choice([GrammarExpr])
    case optional(GrammarExpr)
    case repetition(GrammarExpr)

    /// Nonterminals referenced, in order of appearance.
    public var references: [String] {
        switch self {
        case .nonterminal(let n): [n]
        case .terminal, .range, .special: []
        case .sequence(let items), .choice(let items): items.flatMap(\.references)
        case .optional(let e), .repetition(let e): e.references
        }
    }

    /// The expression written back in EBNF, on one line.
    public var ebnf: String {
        func quoted(_ s: String) -> String { s.contains("\"") ? "'\(s)'" : "\"\(s)\"" }
        return switch self {
        case .terminal(let s): quoted(s)
        case .range(let a, let b): quoted(a) + ".." + quoted(b)
        case .nonterminal(let n): n
        case .special(let text): "? \(text) ?"
        case .sequence(let items):
            items.map { if case .choice = $0 { "( \($0.ebnf) )" } else { $0.ebnf } }.joined(separator: " ")
        case .choice(let alts): alts.map(\.ebnf).joined(separator: " | ")
        case .optional(let e): "[ \(e.ebnf) ]"
        case .repetition(let e): "{ \(e.ebnf) }"
        }
    }
}

public struct GrammarRule: Hashable, Sendable {
    public let name: String
    public let expr: GrammarExpr
}

public struct EBNFError: Error, Hashable, Sendable, CustomStringConvertible {
    public let message: String
    public let offset: Int
    public let language: AppLanguage

    public init(message: String, offset: Int, language: AppLanguage) {
        self.message = message
        self.offset = offset
        self.language = language
    }

    public var description: String {
        language.t("\(message) (position \(offset) in grammar)", "\(message) (posição \(offset) da gramática)")
    }
}

/// Reads the exercises' EBNF: `nome = alt ;` with `|`, `( )`, `[ ]`, `{ }`, `"x"`, `'x'`,
/// `"a".."z"`, `? texto ?` and `(* … *)` comments.
public enum EBNF {
    public static func parse(_ source: String, language: AppLanguage) throws -> [GrammarRule] {
        var p = Parser(Array(source), language: language)
        return try p.rules()
    }

    private struct Parser {
        let s: [Character]
        let language: AppLanguage
        var i = 0
        /// End of the last symbol read and of the space after it: what is missing is pointed out at
        /// the first.
        var symbolEnd = 0
        var spaceEnd = 0
        /// What is still left to close, from the outer group to the inner one.
        var open: [Character] = [";"]

        init(_ s: [Character], language: AppLanguage) {
            self.s = s
            self.language = language
        }

        var current: Character? { i < s.count ? s[i] : nil }

        func error(_ en: String, _ pt: String, at offset: Int? = nil) -> EBNFError {
            EBNFError(message: language.t(en, pt), offset: offset ?? i, language: language)
        }

        func missing(_ c: Character) -> EBNFError {
            error("missing \(c)", "faltou \(c)", at: symbolEnd)
        }

        func starts(_ t: String) -> Bool {
            let chars = Array(t)
            guard i + chars.count <= s.count else { return false }
            return Array(s[i..<(i + chars.count)]) == chars
        }

        mutating func ws() throws {
            if i != spaceEnd { symbolEnd = i }
            defer { spaceEnd = i }
            while true {
                while let c = current, c.isWhitespace { i += 1 }
                if starts("(*") {
                    let start = i
                    i += 2
                    while i < s.count, !starts("*)") { i += 1 }
                    guard i < s.count else { throw error("unterminated comment", "comentário sem fim", at: start) }
                    i += 2
                    continue
                }
                break
            }
        }

        mutating func name() throws -> String {
            guard let c = current, c.isLetter || c == "_" else { throw error("expected a name", "esperava um nome") }
            var out = ""
            while let c = current, c.isLetter || c.isNumber || c == "_" || c == "-" {
                out.append(c)
                i += 1
            }
            return out
        }

        mutating func expect(_ c: Character) throws {
            try ws()
            guard current != nil else { throw missing(c) }
            guard current == c else { throw error("expected \(c)", "esperava \(c)") }
            i += 1
        }

        mutating func string() throws -> String {
            let q = current!
            let start = i
            i += 1
            var out = ""
            while let c = current, c != q, !c.isNewline {
                out.append(c)
                i += 1
            }
            guard current == q else { throw error("unterminated string", "texto sem fim", at: start) }
            i += 1
            return out
        }

        mutating func choice() throws -> GrammarExpr {
            var items = [try sequence()]
            try ws()
            while current == "|" {
                i += 1
                items.append(try sequence())
                try ws()
            }
            return items.count == 1 ? items[0] : .choice(items)
        }

        mutating func sequence() throws -> GrammarExpr {
            var items: [GrammarExpr] = []
            while true {
                try ws()
                guard let c = current, !"|)]};".contains(c) else { break }
                if startsRule { throw missing(open.last!) }
                items.append(try factor())
            }
            return items.count == 1 ? items[0] : .sequence(items)
        }

        /// `nome =`: the next rule already starts here, and the previous one was left open.
        private var startsRule: Bool {
            var ahead = self
            guard (try? ahead.name()) != nil, (try? ahead.ws()) != nil else { return false }
            return ahead.current == "="
        }

        /// The contents of a group, up to the sign that closes it.
        mutating func group(_ close: Character) throws -> GrammarExpr {
            i += 1
            open.append(close)
            defer { open.removeLast() }
            let e = try choice()
            try expect(close)
            return e
        }

        mutating func factor() throws -> GrammarExpr {
            try ws()
            guard let c = current else { throw error("grammar ended mid-rule", "gramática terminou no meio de uma regra") }
            switch c {
            case "\"", "'":
                let text = try string()
                try ws()
                if starts("..") {
                    i += 2
                    try ws()
                    guard current == "\"" || current == "'" else { throw error("expected end of range", "esperava o fim da faixa") }
                    return .range(text, try string())
                }
                return .terminal(text)
            case "?":
                let start = i
                i += 1
                var text = ""
                while let c = current, c != "?" { text.append(c); i += 1 }
                guard current == "?" else { throw error("unterminated ? text ?", "? texto ? sem fim", at: start) }
                i += 1
                return .special(text.trimmingCharacters(in: .whitespaces))
            case "(": return try group(")")
            case "[": return .optional(try group("]"))
            case "{": return .repetition(try group("}"))
            default:
                return .nonterminal(try name())
            }
        }

        mutating func rules() throws -> [GrammarRule] {
            var out: [GrammarRule] = []
            while true {
                try ws()
                if i >= s.count { break }
                let n = try name()
                try expect("=")
                let e = try choice()
                try expect(";")
                out.append(GrammarRule(name: n, expr: e))
            }
            return out
        }
    }
}
