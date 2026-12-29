import Foundation
import LearnCore
import PieceCore

/// O que a busca global procura no TCP.
public enum TCPSearch {
    /// As leituras, uma seção `##` por documento, e os checkpoints, de todas as partes.
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        Part.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
