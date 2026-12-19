import Foundation
import LearnCore

/// Um capítulo de leitura: texto corrido, sem código para escrever.
public struct Reading: Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    /// Markdown com `##`, listas com `- ` e blocos de código.
    public let text: String

    /// A rota da tela da leitura, a mesma da busca, dos marcadores e do `-route`.
    public static func route(_ id: String) -> String { "reading:" + id }

    /// Lê o `index.json` de `folder` e um `<id>.md` por entrada, na ordem do índice.
    public static func load(folder: URL) throws -> [Reading] {
        let index = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        return try index.map { entry in
            let text = try String(contentsOf: folder.appendingPathComponent(entry.id + ".md"), encoding: .utf8)
            return Reading(id: entry.id, title: entry.title, summary: entry.summary, text: text)
        }
    }

    /// O que a busca global procura nas leituras: uma seção `##` por documento. A âncora de uma
    /// seção é o texto do título, que é o que a tela da leitura procura para rolar.
    public static func searchDocuments(_ readings: [Reading]) -> [SearchDocument] {
        readings.flatMap { reading in
            let route = route(reading.id)
            return SearchText.sections(reading.text).map { heading, text in
                heading.map {
                    SearchDocument(kind: .reading, title: SearchText.plain($0), place: reading.title, text: text,
                                   target: SearchTarget(route: route, anchor: $0))
                } ?? SearchDocument(kind: .reading, title: reading.title, text: [reading.summary, text].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                    target: SearchTarget(route: route))
            }
        }
    }

    private struct Entry: Decodable {
        let id: String
        let title: String
        let summary: String
    }
}
