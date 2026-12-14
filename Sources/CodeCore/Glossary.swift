import Foundation
import LearnCore
import os

/// Uma explicação curta de um erro ou pânico conhecido, no idioma do app. O texto fica em
/// `Resources/<curso>/<idioma>/glossary.json`; quem escolhe a explicação de cada mensagem é o
/// curso (o Rust pelo código do erro, o Go e o Shell pelo texto, com `MessageGlossary`).
public struct GlossaryEntry: Sendable, Hashable, Identifiable, Decodable {
    /// O código do erro (`E0382`) ou um nome que identifica a mensagem.
    public let id: String
    public let title: String
    /// Markdown curto: o que aconteceu e o conserto mais comum.
    public let text: String

    public init(id: String, title: String, text: String) {
        self.id = id
        self.title = title
        self.text = text
    }

    public static func file(_ course: CourseID, _ language: AppLanguage) -> URL {
        LearnResources.content(course, language).appendingPathComponent("glossary.json")
    }

    /// As explicações do arquivo, na ordem dele. Sem o arquivo, o curso abre do mesmo jeito: os
    /// erros só não ganham explicação.
    public static func load(from url: URL) -> [GlossaryEntry] {
        do {
            return try JSONDecoder().decode([GlossaryEntry].self, from: Data(contentsOf: url))
        } catch {
            glossaryLog.error("glossário ilegível em \(url.path, privacy: .public): \(error, privacy: .public)")
            return []
        }
    }
}

/// Um glossário em que a explicação é escolhida pelo texto da mensagem, porque o Go e o bash não
/// numeram os erros como o rustc. Os trechos são os mesmos nos dois idiomas (a mensagem sai
/// sempre em inglês) e ficam no Swift do curso, em ordem: os mais específicos antes dos mais
/// gerais, porque a primeira explicação que casa vence.
public struct MessageGlossary: Sendable {
    private let entries: [(entry: GlossaryEntry, patterns: [String])]

    /// Uma explicação sem trechos, ou um trecho sem explicação no arquivo, fica de fora.
    public init(_ course: CourseID, _ language: AppLanguage, patterns: KeyValuePairs<String, [String]>) {
        self.init(file: GlossaryEntry.file(course, language), patterns: patterns)
    }

    public init(file: URL, patterns: KeyValuePairs<String, [String]>) {
        let texts = Dictionary(GlossaryEntry.load(from: file).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        entries = patterns.compactMap { id, patterns in texts[id].map { ($0, patterns) } }
    }

    public var all: [GlossaryEntry] { entries.map(\.entry) }

    public func entry(id: String) -> GlossaryEntry? {
        entries.first { $0.entry.id == id }?.entry
    }

    /// A primeira explicação cujo trecho aparece na mensagem.
    public func match(_ message: String) -> GlossaryEntry? {
        entries.first { $0.patterns.contains { message.contains($0) } }?.entry
    }

    /// As explicações das linhas de uma saída de erro, sem repetir.
    public func matches(inOutput output: String) -> [GlossaryEntry] {
        var seen: Set<String> = []
        return output.components(separatedBy: "\n").compactMap(match).filter { seen.insert($0.id).inserted }
    }
}

private let glossaryLog = Logger(subsystem: "local.learn.learn-things", category: "glossary")
