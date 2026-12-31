import Foundation

/// Até a versão 0.7.0 o código dos cursos tinha nomes em português. O que o aluno escreveu com eles
/// (`agrupar`, `pedidos`) deixaria de passar nos testes, que agora chamam `group` e leem `orders`:
/// ao abrir um progresso daquele tempo, o app troca os nomes do código salvo, uma vez.
///
/// `Resources/<curso>/renames.json` tem, para cada exercício, o nome de antes e o de agora; em SQL a
/// entrada vazia vale para qualquer consulta. Um nome que o aluno já usa para outra coisa fica como
/// está, salvo com `!`, e `nome:` é só a chave de um objeto. Comentários e textos não mudam.
public struct CodeRenames: Sendable {
    private let names: [String: [String: String]]
    private let grammar: Grammar

    /// `nil` num curso cujo código não mudou.
    public init?(for course: CourseID) {
        guard let grammar = Grammar(course),
              let data = try? Data(contentsOf: LearnResources.directory(for: course).appendingPathComponent("renames.json")),
              let names = try? JSONDecoder().decode([String: [String: String]].self, from: data) else { return nil }
        self.init(names: names, grammar: grammar)
    }

    init(names: [String: [String: String]], grammar: Grammar) {
        (self.names, self.grammar) = (names, grammar)
    }

    /// `item` é o id do exercício ou do exemplo; vazio, o código que não é de nenhum.
    public func rename(_ code: String, in item: String = "") -> String {
        let all = (names[""] ?? [:]).merging(names[item] ?? [:]) { $1 }
        guard !all.isEmpty else { return code }
        let text = code as NSString
        let tokens = grammar.tokens.matches(in: code, range: NSRange(location: 0, length: text.length))
        let used = Set(tokens.compactMap { $0.range(at: 2).location == NSNotFound ? nil : grammar.key(text.substring(with: $0.range)) })
        let map = all.compactMapValues { new in
            if new.hasPrefix("!") { return String(new.dropFirst()) }
            return used.contains(new) && all[new] == nil ? nil : new
        }

        func word(_ name: String) -> String {
            guard let new = map[grammar.key(name)] else { return name }
            return grammar.ignoresCase && name.count > 1 && name == name.uppercased() ? new.uppercased() : new
        }
        var out = "", end = 0
        for token in tokens {
            out += text.substring(with: NSRange(location: end, length: token.range.location - end))
            end = token.range.upperBound
            let found = text.substring(with: token.range)
            if token.range(at: 2).location != NSNotFound {
                let isKey = end < text.length && text.character(at: end) == 0x3A
                out += isKey ? map[found + ":"] ?? word(found) : word(found)
            } else if token.range(at: 1).location != NSNotFound {
                out += map[found] ?? interpolated(found, word)
            } else {
                out += found
            }
        }
        return out + text.substring(from: end)
    }

    /// Dentro de um texto só há código no que ele interpola: `{nome}` em Rust, `${nome}` em TypeScript.
    private func interpolated(_ literal: String, _ word: (String) -> String) -> String {
        guard let holes = grammar.holes else { return literal }
        let text = NSMutableString(string: literal)
        for hole in holes.matches(in: literal, range: NSRange(location: 0, length: text.length)).reversed() {
            let inside = text.substring(with: hole.range(at: 1))
            text.replaceCharacters(in: hole.range(at: 1), with: inside.replacing(/[\p{L}_]\w*/) { word(String($0.output)) })
        }
        return text as String
    }

    /// O que é nome, texto e comentário em cada linguagem: o grupo 1 é um texto, e o 2, um nome.
    struct Grammar: Sendable {
        let tokens: NSRegularExpression
        var holes: NSRegularExpression?
        var ignoresCase = false

        func key(_ name: String) -> String { ignoresCase ? name.lowercased() : name }

        init?(_ course: CourseID) {
            let name = #"([\p{L}_]\w*)"#, slashes = #"//[^\n]*|/\*[\s\S]*?\*/"#
            func regex(_ pattern: String) -> NSRegularExpression { try! NSRegularExpression(pattern: pattern) }
            switch course {
            case .rust:
                tokens = regex(slashes + ##"|(r#*"[\s\S]*?"#*|b?"(?:\\[\s\S]|[^"\\])*"|'(?:\\.|[^'\\\n])')|"## + name)
                holes = regex(#"(?<!\{)\{([\p{L}_]\w*)"#)
            case .go:
                tokens = regex(slashes + #"|(`[^`]*`|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])+')|"# + name)
            case .parsers:
                tokens = regex(slashes + #"|(`(?:\\[\s\S]|[^`\\])*`|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|"# + name)
                holes = regex(#"\$\{([^}]*)\}"#)
            case .sql:
                tokens = regex(#"--[^\n]*|/\*[\s\S]*?\*/|('(?:''|[^'])*'|"(?:""|[^"])*")|"# + name)
                ignoresCase = true
            case .shell:
                // O nome de um arquivo é um nome, onde quer que apareça.
                tokens = regex(#"(?<![^\s;])#[^\n]*|(\x00)|([\w.][\w.-]*)"#)
            default:
                return nil
            }
        }
    }
}

/// O progresso de um curso cujo código tinha nomes em português.
public protocol RenamableProgress {
    /// `false` num arquivo de antes da troca.
    var hasEnglishNames: Bool { get set }
    /// Passa cada código salvo, com o id do item dele, por `rename`.
    mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String)
}
