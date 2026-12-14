import Foundation
import LearnCore
import os

/// As mensagens do bash e das ferramentas do macOS que mais aparecem para quem começa,
/// explicadas em inglês e em português. A explicação é escolhida pelo texto da mensagem, que
/// sai sempre em inglês (o app roda tudo com `LANG=en_US.UTF-8`). Os trechos e a ordem ficam
/// aqui; o título e o texto de cada explicação, em `Resources/shell/<idioma>/glossary.json`.
public enum ErrorGlossary {
    public struct Entry: Sendable, Hashable, Identifiable {
        /// Um nome curto e estável, usado nos testes.
        public let id: String
        public let title: String
        /// Markdown curto: o que aconteceu e o conserto mais comum.
        public let text: String
        /// Trechos que identificam a mensagem; basta um aparecer.
        let patterns: [String]
    }

    /// A primeira explicação cujo trecho aparece na mensagem.
    public static func match(_ message: String, in language: AppLanguage) -> Entry? {
        table(language).first { entry in entry.patterns.contains { message.contains($0) } }
    }

    /// As explicações das linhas de uma saída de erro, sem repetir.
    public static func matches(in stderr: String, language: AppLanguage) -> [Entry] {
        var seen: Set<String> = []
        return stderr.components(separatedBy: "\n").compactMap { match($0, in: language) }.filter { seen.insert($0.id).inserted }
    }

    public static func entry(id: String, in language: AppLanguage) -> Entry? {
        table(language).first { $0.id == id }
    }

    public static func all(in language: AppLanguage) -> [Entry] { table(language) }

    static func table(_ language: AppLanguage) -> [Entry] { language == .pt ? portuguese : english }

    static let portuguese = entries(.pt)
    static let english = entries(.en)

    /// Os trechos de cada explicação, pelo id. Em ordem: as mensagens mais específicas antes das
    /// mais gerais.
    static let patterns: KeyValuePairs<String, [String]> = [
        "crlf": ["$'\\r'"],
        "bash4": ["-A: invalid option", "mapfile: command not found", "readarray: command not found", "^^}: bad substitution",
                  ",,}: bad substitution", "^}: bad substitution"],
        "nao-encontrado": ["command not found"],
        "token-inesperado": ["syntax error near unexpected token"],
        "fim-inesperado": ["unexpected end of file", "unexpected EOF while looking for matching"],
        "nao-definida": ["unbound variable"],
        "substituicao": ["bad substitution"],
        "inteiro-esperado": ["integer expression expected"],
        "muitos-argumentos": ["too many arguments"],
        "operador-unario": ["unary operator expected", "binary operator expected"],
        "colchete": ["missing `]'", "missing `]]'"],
        "base": ["value too great for base"],
        "divisao-zero": ["division by 0"],
        "operando": ["operand expected", "syntax error in expression"],
        "redirecionamento": ["ambiguous redirect"],
        "somente-leitura": ["readonly variable"],
        "identificador": ["not a valid identifier"],
        "indice": ["bad array subscript"],
        "opcao-invalida": ["invalid option", "illegal option", "unrecognized option"],
        "sed-s": ["unterminated substitute", "unescaped newline inside substitute pattern", "unterminated s command"],
        "awk-sintaxe": ["awk: syntax error", "awk: illegal statement", "awk: non-terminated"],
        "sem-arquivo": ["No such file or directory"],
        "permissao": ["Permission denied"],
        "e-pasta": ["Is a directory"],
    ]

    static func entries(_ language: AppLanguage) -> [Entry] {
        let texts = load(from: file(language))
        return patterns.compactMap { id, patterns in
            texts[id].map { Entry(id: id, title: $0.title, text: $0.text, patterns: patterns) }
        }
    }

    static func file(_ language: AppLanguage) -> URL {
        LearnResources.content(.shell, language).appendingPathComponent("glossary.json")
    }

    struct Text: Decodable {
        let id: String
        let title: String
        let text: String
    }

    /// Sem o arquivo, o curso abre do mesmo jeito: as mensagens só não ganham explicação.
    static func load(from url: URL) -> [String: Text] {
        do {
            let texts = try JSONDecoder().decode([Text].self, from: Data(contentsOf: url))
            return Dictionary(texts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            glossaryLog.error("glossário ilegível em \(url.path, privacy: .public): \(error, privacy: .public)")
            return [:]
        }
    }
}

private let glossaryLog = Logger(subsystem: "local.learn.learn-things", category: "glossary")
