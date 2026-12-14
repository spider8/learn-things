import Foundation
import LearnCore
import os

/// Os erros do compilador que mais aparecem para quem começa, explicados em poucas linhas, em
/// inglês e em português. A explicação completa, em inglês, vem do próprio rustc
/// (`Diagnostic.explanation`). As explicações ficam em `Resources/rust/<idioma>/glossary.json`,
/// uma por código de erro.
public enum ErrorGlossary {
    public struct Entry: Sendable, Hashable, Decodable {
        public let code: String
        public let title: String
        /// Markdown curto: o que aconteceu e o conserto mais comum.
        public let text: String

        enum CodingKeys: String, CodingKey {
            case code = "id", title, text
        }
    }

    public static func entry(_ code: String?, in language: AppLanguage) -> Entry? {
        code.flatMap { table(language)[$0] }
    }

    public static func all(in language: AppLanguage) -> [Entry] {
        table(language).values.sorted { $0.code < $1.code }
    }

    static func table(_ language: AppLanguage) -> [String: Entry] {
        language == .pt ? portuguese : english
    }

    static let portuguese = load(from: file(.pt))
    static let english = load(from: file(.en))

    static func file(_ language: AppLanguage) -> URL {
        LearnResources.content(.rust, language).appendingPathComponent("glossary.json")
    }

    /// Sem o arquivo, o curso abre do mesmo jeito: os erros só não ganham explicação.
    static func load(from url: URL) -> [String: Entry] {
        do {
            let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))
            return Dictionary(entries.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            glossaryLog.error("glossário ilegível em \(url.path, privacy: .public): \(error, privacy: .public)")
            return [:]
        }
    }
}

private let glossaryLog = Logger(subsystem: "local.learn.learn-things", category: "glossary")
