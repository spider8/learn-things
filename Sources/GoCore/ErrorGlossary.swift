import Foundation
import LearnCore
import os

/// As mensagens do compilador, do `go vet` e do runtime que mais aparecem para quem começa,
/// explicadas em inglês e em português. O Go não numera os erros como o rustc: a explicação é
/// escolhida pelo texto da mensagem. Os trechos e a ordem ficam aqui; o título e o texto de cada
/// explicação, em `Resources/go/<idioma>/glossary.json`.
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

    /// A primeira explicação cujo trecho aparece na mensagem. Os trechos são os mesmos nos dois
    /// idiomas: a mensagem do Go é sempre em inglês.
    public static func match(_ message: String, in language: AppLanguage) -> Entry? {
        table(language).first { entry in entry.patterns.contains { message.contains($0) } }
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
        // Compilador
        "nao-usada": ["declared and not used"],
        "import-nao-usado": ["imported and not used"],
        "sem-retorno": ["missing return"],
        "sem-variavel-nova": ["no new variables on left side of :="],
        "quantidade-valores": ["assignment mismatch"],
        "argumentos": ["not enough arguments in call", "too many arguments in call"],
        "valores-de-retorno": ["too many return values", "not enough return values"],
        "condicao-nao-booleana": ["non-boolean condition", "non-boolean"],
        "transborda": ["overflows"],
        "restricao-operador": ["cannot use operator"],
        "sem-inferencia": ["cannot infer"],
        "tipos-misturados": ["mismatched types"],
        "falta-til": ["possibly missing ~"],
        "nao-implementa": ["does not implement", "does not satisfy"],
        "tipos-incompativeis": ["cannot use"],
        "sem-campo-ou-metodo": ["has no field or method"],
        "nao-exportado": ["cannot refer to unexported", "(but have "],
        "indefinido": ["undefined:"],
        "nao-atribuivel": ["cannot assign to"],
        "chave-invalida": ["invalid map key type"],
        "valor-ignorado": ["is not used"],
        "indice-fixo": ["out of bounds"],
        "sintaxe": ["syntax error"],
        // go vet
        "vet-formato": ["format %", "wrong number of args", "call has arguments but no formatting directives", "missing argument for"],
        "vet-println": ["possible Printf formatting directive"],
        "vet-trava-copiada": ["copies lock value", "passes lock by value", "lock by value"],
        "vet-inalcancavel": ["unreachable code"],
        // Runtime
        "panico-nil": ["nil pointer dereference", "invalid memory address"],
        "panico-mapa-nil": ["assignment to entry in nil map"],
        "panico-indice": ["index out of range", "slice bounds out of range"],
        "panico-divisao": ["integer divide by zero"],
        "panico-deadlock": ["all goroutines are asleep"],
        "panico-canal-fechado": ["send on closed channel", "close of closed channel", "close of nil channel"],
        "panico-mapa-concorrente": ["concurrent map"],
        "panico-conversao": ["interface conversion"],
    ]

    static func entries(_ language: AppLanguage) -> [Entry] {
        let texts = load(from: file(language))
        return patterns.compactMap { id, patterns in
            texts[id].map { Entry(id: id, title: $0.title, text: $0.text, patterns: patterns) }
        }
    }

    static func file(_ language: AppLanguage) -> URL {
        LearnResources.content(.go, language).appendingPathComponent("glossary.json")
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
