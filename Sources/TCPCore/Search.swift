import Foundation
import LearnCore
import PieceCore

/// What global search looks for in TCP.
public enum TCPSearch {
    /// The readings, one `##` section per document, and the checkpoints, from all the parts.
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        Part.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
