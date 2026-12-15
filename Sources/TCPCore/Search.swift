import Foundation
import LearnCore

/// O que a busca global procura no TCP.
public enum TCPSearch {
    /// As leituras, uma seção `##` por documento, e os checkpoints, das duas partes. A âncora de
    /// uma seção é o texto do título, que é o que a `ReadingView` procura para rolar.
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        Part.allCases.flatMap { part in
            let readings = ((try? Reading.loadAll(from: resources, part: part, language: language)) ?? []).flatMap { reading in
                let route = "reading:" + reading.id
                return SearchText.sections(reading.text).map { heading, text in
                    heading.map {
                        SearchDocument(kind: .reading, title: SearchText.plain($0), place: reading.title, text: text,
                                       target: SearchTarget(route: route, anchor: $0))
                    } ?? SearchDocument(kind: .reading, title: reading.title, text: [reading.summary, text].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                        target: SearchTarget(route: route))
                }
            }
            return readings + ((try? CheckpointBook.searchDocuments(from: resources, part: part, language: language)) ?? [])
        }
    }
}
