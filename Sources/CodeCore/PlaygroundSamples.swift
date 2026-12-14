import Foundation
import LearnCore
import os

/// Um exemplo curto para começar, no painel do Rascunho de arquivo único (Go e Shell).
public struct PlaygroundSample: Sendable, Equatable {
    public let title: String
    public let code: String
    /// A entrada e os argumentos que o exemplo pede; vazios na maioria.
    public var input = ""
    public var arguments = ""

    public init(title: String, code: String, input: String = "", arguments: String = "") {
        self.title = title
        self.code = code
        self.input = input
        self.arguments = arguments
    }
}

/// Os exemplos do Rascunho de um curso, em `Resources/<curso>/<idioma>/playground`: um arquivo
/// por exemplo e o `index.json` com o arquivo, o título e, quando o exemplo pede, a entrada e os
/// argumentos, na ordem do painel. O primeiro é também o código com que o Rascunho abre. Lidos
/// uma vez, na criação: o painel pede a lista a cada vez que se desenha.
public struct PlaygroundSamples: Sendable {
    private let english: [PlaygroundSample]
    private let portuguese: [PlaygroundSample]

    public init(_ course: CourseID) {
        english = Self.load(course, .en)
        portuguese = Self.load(course, .pt)
    }

    public func all(in language: AppLanguage) -> [PlaygroundSample] {
        language == .pt ? portuguese : english
    }

    public func starter(_ language: AppLanguage) -> String {
        all(in: language).first?.code ?? ""
    }

    /// Um arquivo que falta deixa o exemplo de fora, e um índice que falta deixa a lista vazia:
    /// o Rascunho abre do mesmo jeito, só que sem o exemplo.
    public static func load(_ course: CourseID, _ language: AppLanguage, from content: URL? = nil) -> [PlaygroundSample] {
        let folder = (content ?? LearnResources.content(course, language)).appendingPathComponent("playground")
        let entries: [Entry]
        do {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        } catch {
            playgroundLog.error("\(course.rawValue, privacy: .public) playground index (\(language.rawValue, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return []
        }
        return entries.compactMap { entry in
            do {
                let code = try String(contentsOf: folder.appendingPathComponent(entry.file), encoding: .utf8)
                return PlaygroundSample(title: entry.title, code: code, input: entry.input ?? "", arguments: entry.arguments ?? "")
            } catch {
                playgroundLog.error("\(course.rawValue, privacy: .public) playground \(entry.file, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
    }

    private struct Entry: Decodable {
        let file: String
        let title: String
        let input: String?
        let arguments: String?
    }
}

private let playgroundLog = Logger(subsystem: "local.learn.learn-things", category: "playground")
