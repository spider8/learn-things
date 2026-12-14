import Foundation
import LearnCore
import os

/// Os exemplos curtos do painel do Rascunho, em `Resources/go/<idioma>/playground`: um `.go` por
/// exemplo e o `index.json` com o arquivo e o título de cada um, na ordem do painel. O primeiro
/// é também o código com que o Rascunho abre.
public enum GoPlayground {
    public struct Sample: Sendable, Equatable {
        public let title: String
        public let code: String
    }

    public static func samples(_ language: AppLanguage) -> [Sample] {
        language == .pt ? portuguese : english
    }

    public static func starter(_ language: AppLanguage) -> String {
        samples(language).first?.code ?? ""
    }

    /// Lidos uma vez: o painel pede a lista a cada vez que se desenha.
    private static let english = load(.en)
    private static let portuguese = load(.pt)

    /// Um arquivo que falta deixa o exemplo de fora, e um índice que falta deixa a lista vazia:
    /// o Rascunho abre do mesmo jeito, só que sem o exemplo.
    public static func load(_ language: AppLanguage, from content: URL? = nil) -> [Sample] {
        let folder = (content ?? LearnResources.content(.go, language)).appendingPathComponent("playground")
        let entries: [Entry]
        do {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        } catch {
            playgroundLog.error("go playground index (\(language.rawValue, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return []
        }
        return entries.compactMap { entry in
            do {
                let code = try String(contentsOf: folder.appendingPathComponent(entry.file), encoding: .utf8)
                return Sample(title: entry.title, code: code)
            } catch {
                playgroundLog.error("go playground \(entry.file, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
    }

    private struct Entry: Decodable {
        let file: String
        let title: String
    }
}

private let playgroundLog = Logger(subsystem: "local.learn.learn-things", category: "playground")
