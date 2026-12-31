import Foundation
import LearnCore

/// A Pocket Network or HTTP Client scenario as the screens name it. Challenges are scenarios
/// too, but their text comes with the challenge, in `challenges.json`.
public struct ScenarioText: Hashable, Sendable, Decodable {
    public let title: String
    public let summary: String

    /// Reads `<lang>/scenarios.json`, keyed by the scenario's id in the engine.
    public static func loadAll(from resources: URL, language: AppLanguage) throws -> [String: ScenarioText] {
        try decodeContent([String: ScenarioText].self, "scenarios.json", from: resources, language: language)
    }
}

/// The fixed paragraphs of the Overview, Challenges, and HTTP Client screens, from
/// `<lang>/screens.json`. What depends on progress or on a run stays in the views.
public struct ScreenTexts: Hashable, Sendable, Decodable {
    public let overview: Overview
    public let challenges: Challenges
    public let httpClient: HTTPClient

    public struct Overview: Hashable, Sendable, Decodable {
        /// Why the numbering skips 4.
        public let noCheckpoint4: String
        /// The application layer, on top of the stack map.
        public let application: String
        public let shortcuts: Shortcuts
    }

    /// What each Overview card leads to, below its title.
    public struct Shortcuts: Hashable, Sendable, Decodable {
        public let path: String
        public let bits: String
        public let driver: String
        public let wire: String
        public let fundamentals: String
        public let network: String
        public let sender: String
        public let challenges: String
        public let http: String
        public let httpClient: String
        public let beyond: String
    }

    public struct Challenges: Hashable, Sendable, Decodable {
        /// How to read the results, in Markdown.
        public let guide: String
        public let tip: String
    }

    public struct HTTPClient: Hashable, Sendable, Decodable {
        /// What happens between ana and web, in Markdown.
        public let guide: String
        /// Under the editor of "Your request".
        public let requestHint: String
    }

    public static func load(from resources: URL, language: AppLanguage) throws -> ScreenTexts {
        try decodeContent(ScreenTexts.self, "screens.json", from: resources, language: language)
    }
}

/// Decodes `<lang>/<name>` from the course resources.
func decodeContent<T: Decodable>(_ type: T.Type, _ name: String, from resources: URL, language: AppLanguage) throws -> T {
    let url = resources.appendingPathComponent(language.rawValue).appendingPathComponent(name)
    return try JSONDecoder().decode(type, from: Data(contentsOf: url))
}
