import Foundation

/// O que um BEGIN, START TRANSACTION ou SET TRANSACTION pede: o que não foi escrito fica `nil`.
struct TransactionModes: Hashable, Sendable {
    enum Level: String, Hashable, Sendable {
        case readUncommitted = "READ UNCOMMITTED", readCommitted = "READ COMMITTED"
        case repeatableRead = "REPEATABLE READ", serializable = "SERIALIZABLE"
    }

    var level: Level?
    var readOnly: Bool?
    var deferrable: Bool?

    /// Como o comando se escreve. O último de cada tipo vale, como no servidor.
    var sql: String {
        [level.map { "ISOLATION LEVEL \($0.rawValue)" }, readOnly.map { $0 ? "READ ONLY" : "READ WRITE" }, deferrable.map { $0 ? "DEFERRABLE" : "NOT DEFERRABLE" }]
            .compactMap { $0 }.joined(separator: ", ")
    }

    /// `later` por cima deste.
    func overridden(by later: TransactionModes) -> TransactionModes {
        TransactionModes(level: later.level ?? level, readOnly: later.readOnly ?? readOnly, deferrable: later.deferrable ?? deferrable)
    }
}

/// Um comando que controla a transação, lido pela gramática inteira do PostgreSQL 18 (`TransactionStmt` e
/// `SET TRANSACTION` em gram.y), com comentários e quebras de linha em qualquer lugar. O que não é dessa
/// gramática não é um comando de transação: o servidor o recebe e dá o erro de sintaxe.
enum TransactionCommand: Hashable, Sendable {
    case begin(TransactionModes)
    /// COMMIT e END.
    case commit(chain: Bool)
    /// ROLLBACK e ABORT.
    case rollback(chain: Bool)
    case savepoint(String)
    case release(String)
    case rollbackTo(String)
    case prepare
    /// COMMIT PREPARED e ROLLBACK PREPARED, que não rodam dentro de uma transação.
    case finishPrepared
    case setTransaction(TransactionModes)

    private static let first: Set<String> = ["begin", "start", "commit", "end", "rollback", "abort", "savepoint", "release", "prepare", "set"]

    init?(_ text: String) {
        // Quase todo comando para aqui, sem passar pelas palavras de um script grande.
        guard let word = SQLWords(text, limit: 1).words.first, Self.first.contains(word) else { return nil }
        var words = SQLWords(text, limit: 40).words[...]
        guard let command = Self.read(&words), words.isEmpty else { return nil }
        self = command
    }

    private static func read(_ words: inout ArraySlice<String>) -> TransactionCommand? {
        func take(_ wanted: String...) -> Bool {
            guard words.starts(with: wanted) else { return false }
            words.removeFirst(wanted.count)
            return true
        }
        func name() -> String? {
            guard let word = words.first, let c = word.first, c == "\"" || c == "_" || c.isLetter || !c.isASCII else { return nil }
            words.removeFirst()
            // Um nome entre aspas que não precisava delas é o mesmo nome sem elas.
            let bare = word.dropFirst().dropLast()
            return c == "\"" && bare.wholeMatch(of: /[a-z_][a-z0-9_$]*/) != nil ? String(bare) : word
        }
        func literal() -> Bool {
            _ = take("e") || take("u", "&")
            guard words.first?.hasPrefix("'") == true || words.first?.hasPrefix("$") == true else { return false }
            repeat { words.removeFirst() } while words.first?.hasPrefix("'") == true
            return true
        }
        func chain() -> Bool? {
            if take("and", "no", "chain") { return false }
            return take("and", "chain") ? true : false
        }
        switch words.removeFirst() {
        case "begin":
            _ = take("work") || take("transaction")
            return modes(&words).map(Self.begin)
        case "start":
            return take("transaction") ? modes(&words).map(Self.begin) : nil
        case "commit":
            if take("prepared") { return literal() ? .finishPrepared : nil }
            _ = take("work") || take("transaction")
            return chain().map(Self.commit)
        case "end":
            _ = take("work") || take("transaction")
            return chain().map(Self.commit)
        case "rollback":
            if take("prepared") { return literal() ? .finishPrepared : nil }
            _ = take("work") || take("transaction")
            guard take("to") else { return chain().map(Self.rollback) }
            // `savepoint` também pode ser o nome.
            if words.count > 1 { _ = take("savepoint") }
            return name().map(Self.rollbackTo)
        case "abort":
            _ = take("work") || take("transaction")
            return chain().map(Self.rollback)
        case "savepoint":
            return name().map(Self.savepoint)
        case "release":
            if words.count > 1 { _ = take("savepoint") }
            return name().map(Self.release)
        case "prepare":
            return take("transaction") && literal() ? .prepare : nil
        case "set":
            _ = take("local") || take("session")
            guard take("transaction"), !words.isEmpty else { return nil }
            return modes(&words).map(Self.setTransaction)
        default:
            return nil
        }
    }

    /// Os modos, separados por vírgula ou só por espaço, até o fim do comando.
    private static func modes(_ words: inout ArraySlice<String>) -> TransactionModes? {
        var out = TransactionModes()
        var isFirst = true
        while !words.isEmpty {
            if words.first == "," {
                guard !isFirst else { return nil }
                words.removeFirst()
            }
            isFirst = false
            let known: [([String], (inout TransactionModes) -> Void)] = [
                (["isolation", "level", "read", "uncommitted"], { $0.level = .readUncommitted }),
                (["isolation", "level", "read", "committed"], { $0.level = .readCommitted }),
                (["isolation", "level", "repeatable", "read"], { $0.level = .repeatableRead }),
                (["isolation", "level", "serializable"], { $0.level = .serializable }),
                (["read", "only"], { $0.readOnly = true }),
                (["read", "write"], { $0.readOnly = false }),
                (["deferrable"], { $0.deferrable = true }),
                (["not", "deferrable"], { $0.deferrable = false }),
            ]
            guard let (phrase, set) = known.first(where: { words.starts(with: $0.0) }) else { return nil }
            words.removeFirst(phrase.count)
            set(&out)
        }
        return out
    }
}

/// Em que transação uma sessão está, seguindo os comandos que rodaram nela sem erro. É o que o laboratório de
/// concorrência usa para saber se uma leitura a mais mudaria o comportamento da sessão.
public struct TransactionTrace: Hashable, Sendable {
    public private(set) var isOpen = false
    public private(set) var isolation: IsolationLevel = .readCommitted
    /// Já rodou uma consulta: a foto de REPEATABLE READ e SERIALIZABLE está tirada.
    public private(set) var hasSnapshot = false

    public init() {}

    public mutating func follow(_ sql: String) {
        for statement in SQLText.split(sql).map(\.text) {
            switch TransactionCommand(statement) {
            case .begin(let modes):
                if !isOpen { self = TransactionTrace() }
                isOpen = true
                set(modes)
            case .commit(let chain), .rollback(let chain):
                if chain { hasSnapshot = false } else { self = TransactionTrace() }
            case .prepare: self = TransactionTrace()
            case .setTransaction(let modes): if isOpen { set(modes) }
            case .savepoint, .release, .rollbackTo, .finishPrepared: break
            case nil: if isOpen, SQLText.takesSnapshot(statement) { hasSnapshot = true }
            }
        }
    }

    private mutating func set(_ modes: TransactionModes) {
        guard let level = modes.level else { return }
        isolation = IsolationLevel(rawValue: level.rawValue) ?? .readCommitted
    }
}

/// As palavras de um comando, sem os comentários: em minúsculas fora de aspas, como o servidor as lê, e com as
/// aspas onde elas foram escritas (`"to"` é um nome, `to` é da gramática).
struct SQLWords {
    private(set) var words: [String] = []

    init(_ text: String, limit: Int) {
        // Só a primeira palavra: não vale a pena copiar um comando de megabytes para lê-la.
        let s = limit == 1 ? Array(text.unicodeScalars.prefix(400)) : Array(text.unicodeScalars)
        func at(_ i: Int) -> Unicode.Scalar? { i < s.count ? s[i] : nil }
        func isWord(_ c: Unicode.Scalar) -> Bool { c == "_" || c == "$" || !c.isASCII || c.properties.isAlphabetic || ("0"..."9").contains(c) }
        var i = 0
        while i < s.count, words.count < limit {
            let c = s[i]
            if c.isASCII, c.properties.isWhitespace { i += 1; continue }
            if c == "-", at(i + 1) == "-" {
                while i < s.count, s[i] != "\n", s[i] != "\r" { i += 1 }
                continue
            }
            if c == "/", at(i + 1) == "*" {
                i = Self.endOfComment(s, from: i)
                continue
            }
            let start = i
            if c == "'" || c == "\"" {
                i += 1
                while i < s.count {
                    if s[i] == c { if at(i + 1) == c { i += 2; continue }; break }
                    i += 1
                }
                i = min(i + 1, s.count)
                words.append(Self.string(s[start..<i]))
                continue
            }
            if isWord(c) {
                while let next = at(i), isWord(next) { i += 1 }
                words.append(String(Self.string(s[start..<i]).map { $0.isASCII ? Character($0.lowercased()) : $0 }))
                continue
            }
            words.append(String(Character(c)))
            i += 1
        }
    }

    private static func string(_ s: ArraySlice<Unicode.Scalar>) -> String {
        var out = String.UnicodeScalarView()
        out.append(contentsOf: s)
        return String(out)
    }

    /// O índice depois de um comentário de bloco, que o PostgreSQL deixa pôr dentro de outro.
    static func endOfComment(_ s: [Unicode.Scalar], from start: Int) -> Int {
        var i = start + 2, depth = 1
        while i < s.count, depth > 0 {
            let next = i + 1 < s.count ? s[i + 1] : nil
            if s[i] == "/", next == "*" { depth += 1; i += 2 }
            else if s[i] == "*", next == "/" { depth -= 1; i += 2 }
            else { i += 1 }
        }
        return min(i, s.count)
    }
}
