import Foundation
import LearnCore

/// The pocket editor's final challenge: a text and a sequence of commands, each with a prediction
/// question. `tools/editor/challenge.mjs` checks the answers in Vim.
public struct Challenge: Decodable, Sendable, Equatable {
    public enum Subject: String, Decodable, Sendable {
        /// What line `row` says.
        case line
        /// How many pieces the piece table is in.
        case pieces
    }

    public struct Step: Decodable, Sendable, Equatable {
        /// The keys in the test notation (`2wcwazul<Esc>`).
        public let keys: String
        /// Without it in the file, the question is about the line.
        public let asks: Subject?
        /// The line asked about, counted from 1.
        public let row: Int
        public let choices: [String]
        public let answer: Int
        public let why: String
    }

    public let text: String
    public let steps: [Step]

    public static func load(from resources: URL, language: AppLanguage) throws -> Challenge {
        let data = try Data(contentsOf: resources.appendingPathComponent("lab/challenge.json"))
        let both = try JSONDecoder().decode([String: Challenge].self, from: data)
        guard let challenge = both[language.rawValue] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return challenge
    }
}
