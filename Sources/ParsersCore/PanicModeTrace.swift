import LearnCore

/// The panic mode of the production chapter on the grammar of the `panico` exercise: `let nome =
/// expr;` and `print expr;`. The synchronization set is chosen by the user; with `;`, `let` and
/// `print` the errors are those of the exercise's solution, and the test compares the two.
public struct PanicModeTrace: Sendable {
    public struct Token: Sendable, Hashable {
        public enum Kind: Sendable { case number, name, keyword, symbol }
        public let kind: Kind
        public let text: String
        public let start: Int
    }

    /// What happened to each token up to a step.
    public enum Fate: Sendable, Hashable { case waiting, read, wrong, discarded }

    public struct Step: Sendable {
        public enum Kind: Sendable { case start, statement, error, discard, sync, done }
        public let kind: Kind
        public let fates: [Fate]
        /// The next token; `tokens.count` at the end.
        public let position: Int
        public let good: Int
        public let errors: Int
        /// Short HTML, with <code>.
        public let message: String
    }

    /// A statement that parsed.
    public struct Statement: Sendable, Hashable {
        public let range: Range<Int>
        public let declares: String?
        public let uses: [String]
    }

    public static let candidates = [";", "let", "print"]

    public let tokens: [Token]
    public private(set) var steps: [Step] = []
    public private(set) var statements: [Statement] = []
    /// The positions of the errors, in characters.
    public private(set) var errors: [Int] = []

    /// The names used without a declaration that survived: the error the next stage would report.
    public var undeclared: [String] {
        var known: Set<String> = []
        var missing: [String] = []
        for s in statements {
            missing += s.uses.filter { !known.contains($0) && !missing.contains($0) }
            if let name = s.declares { known.insert(name) }
        }
        return missing
    }

    private let language: AppLanguage
    private var fates: [Fate]
    private var position = 0
    private var uses: [String] = []

    private struct Problem: Error { let expected: String }

    public init(_ source: String, sync: Set<String>, language: AppLanguage) {
        tokens = Self.lex(source)
        self.language = language
        let length = source.count
        fates = Array(repeating: .waiting, count: tokens.count)
        record(.start, t("The parser is about to read the first statement.", "O parser vai ler a primeira instrução."))
        while position < tokens.count {
            let start = position
            uses = []
            do {
                let declared = try statement()
                for i in start..<position { fates[i] = .read }
                statements.append(Statement(range: start..<position, declares: declared, uses: uses))
                record(.statement, t("\(quote(start..<position)) is a whole statement.", "\(quote(start..<position)) é uma instrução inteira."))
            } catch {
                for i in start..<position { fates[i] = .read }
                errors.append(position < tokens.count ? tokens[position].start : length)
                if position < tokens.count { fates[position] = .wrong }
                let expected = (error as? Problem)?.expected ?? ""
                record(.error, t("Error at \(shown): expected \(expected). The parser writes it down and starts to panic.", "Erro em \(shown): esperava \(expected). O parser anota e entra em pânico."))
                synchronize(sync)
            }
        }
        record(.done, t(
            "End of the text: \(errors.count) \(errors.count == 1 ? "error" : "errors") reported, \(statements.count) good \(statements.count == 1 ? "statement" : "statements").",
            "Fim do texto: \(errors.count) \(errors.count == 1 ? "erro anotado" : "erros anotados"), \(statements.count) \(statements.count == 1 ? "instrução boa" : "instruções boas")."
        ))
    }

    private mutating func synchronize(_ sync: Set<String>) {
        while position < tokens.count {
            let text = tokens[position].text
            if text == ";", sync.contains(";") {
                fates[position] = .discarded
                position += 1
                record(.sync, t("\(code(";")) ends the bad statement. It goes too, and the parser starts over right after it.", "\(code(";")) termina a instrução ruim. Ele também sai, e o parser recomeça logo depois."))
                return
            }
            if tokens[position].kind == .keyword, sync.contains(text) {
                if fates[position] == .wrong { fates[position] = .waiting }
                record(.sync, t("\(code(text)) starts a statement, so it stays. The parser starts over from it.", "\(code(text)) começa uma instrução, então fica. O parser recomeça dele."))
                return
            }
            let known = Self.candidates.contains(text)
            fates[position] = .discarded
            position += 1
            record(.discard, known
                ? t("\(code(text)) isn't in the set: it's thrown away like any other token.", "\(code(text)) não está no conjunto: é jogado fora como qualquer outro token.")
                : t("\(code(text)) is thrown away.", "\(code(text)) é jogado fora."))
        }
    }

    // MARK: - The grammar

    private mutating func statement() throws -> String? {
        if match("let") {
            guard position < tokens.count, tokens[position].kind == .name else { throw Problem(expected: t("a name", "um nome")) }
            let name = tokens[position].text
            position += 1
            try expect("=")
            try expression()
            try expect(";")
            return name
        }
        guard match("print") else { throw Problem(expected: t("\(code("let")) or \(code("print"))", "\(code("let")) ou \(code("print"))")) }
        try expression()
        try expect(";")
        return nil
    }

    private mutating func expression() throws {
        try term()
        while match("+") || match("-") { try term() }
    }

    private mutating func term() throws {
        if position < tokens.count, tokens[position].kind == .number || tokens[position].kind == .name {
            if tokens[position].kind == .name { uses.append(tokens[position].text) }
            position += 1
            return
        }
        guard match("(") else { throw Problem(expected: t("a number, a name or \(code("("))", "um número, um nome ou \(code("("))")) }
        try expression()
        try expect(")")
    }

    private mutating func match(_ text: String) -> Bool {
        guard position < tokens.count, tokens[position].text == text else { return false }
        position += 1
        return true
    }

    private mutating func expect(_ text: String) throws {
        guard match(text) else { throw Problem(expected: code(text)) }
    }

    // MARK: - Lexer and text

    private static func lex(_ source: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(source)
        var i = 0
        func isWord(_ c: Character) -> Bool { c == "_" || c.isASCII && (c.isLetter || c.isNumber) }
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace { i += 1; continue }
            var j = i + 1
            let kind: Token.Kind
            if c.isASCII, c.isNumber {
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1 }
                kind = .number
            } else if isWord(c) {
                while j < chars.count, isWord(chars[j]) { j += 1 }
                kind = ["let", "print"].contains(String(chars[i..<j])) ? .keyword : .name
            } else {
                kind = .symbol
            }
            tokens.append(Token(kind: kind, text: String(chars[i..<j]), start: i))
            i = j
        }
        return tokens
    }

    private var shown: String { position < tokens.count ? code(tokens[position].text) : t("the end of the text", "o fim do texto") }
    private func quote(_ range: Range<Int>) -> String { code(tokens[range].map(\.text).joined(separator: " ")) }
    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }
    private func code(_ text: String) -> String { TraceText.code(text) }

    private mutating func record(_ kind: Step.Kind, _ message: String) {
        steps.append(Step(kind: kind, fates: fates, position: position, good: statements.count, errors: errors.count, message: message))
    }
}
