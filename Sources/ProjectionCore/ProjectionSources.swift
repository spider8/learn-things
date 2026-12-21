import Foundation
import LearnCore
import PieceCore

public struct ProjectionSources: Sendable {
    public static var resourceDirectory: URL { LearnResources.directory(for: .projection) }
    let scripts: [PieceScript]
    let scene: [PieceScript]
    let pieces: String
    let sucrase: String
    let harness: String

    /// O que os testes de um checkpoint carregam, na ordem: o que vem pronto, as peças e o que os
    /// testes usam.
    static let pieceScripts = ["kernel", "pieces", "reference", "testkit"]
    /// O que o laboratório carrega por cima disso para desenhar.
    static let sceneScripts = ["draw", "flat", "solid", "globe", "scene"]

    public static func load(from resources: URL) throws -> Self {
        func read(_ name: String) throws -> String {
            try String(contentsOf: resources.appendingPathComponent("js/\(name).ts"), encoding: .utf8)
        }
        return Self(scripts: try pieceScripts.map { PieceScript(name: $0, source: try read($0)) },
                    scene: try sceneScripts.map { PieceScript(name: $0, source: try read($0)) },
                    pieces: try read("pieces"), sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
                    harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8))
    }
}

public enum ProjectionPart: String, Sendable, CaseIterable {
    case plane, tilt, volume, camera, board

    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        resources.appendingPathComponent(language.rawValue).appendingPathComponent(rawValue).appendingPathComponent(name)
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: ProjectionSources, part: ProjectionPart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: sources.pieces, language: language)
    }

    static func items(from resources: URL, part: ProjectionPart, language: AppLanguage) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    static func loadAll(from resources: URL, part: ProjectionPart, language: AppLanguage) throws -> [Reading] {
        try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// O que a busca global procura no curso: as leituras, uma seção por documento, e os checkpoints.
public enum ProjectionSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        ProjectionPart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
