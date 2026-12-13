import Foundation
import LearnCore

/// Um capítulo de leitura (Fundamentos, ou os do HTTP): texto corrido, sem código para escrever.
public struct Reading: Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    /// Markdown com `##`, listas com `- ` e blocos de código.
    public let text: String

    /// Reads `<lang>/readings/index.json` (or `<lang>/http/readings/`) and one `<id>.md` per entry, in index order.
    public static func loadAll(from resources: URL, part: Part = .tcp, language: AppLanguage = .en) throws -> [Reading] {
        let folder = part.directory(in: resources.appendingPathComponent(language.rawValue)).appendingPathComponent("readings")
        let index = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        return try index.map { entry in
            let text = try String(contentsOf: folder.appendingPathComponent(entry.id + ".md"), encoding: .utf8)
            return Reading(id: entry.id, title: entry.title, summary: entry.summary, text: text)
        }
    }

    private struct Entry: Decodable {
        let id: String
        let title: String
        let summary: String
    }
}
