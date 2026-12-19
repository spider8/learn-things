import Foundation
import LearnCore

/// O desafio final do Editor de bolso: um texto e uma sequência de comandos, cada um com uma
/// pergunta de previsão sobre uma linha. `tools/editor/challenge.mjs` confere as respostas no Vim.
public struct Challenge: Decodable, Sendable, Equatable {
    public struct Step: Decodable, Sendable, Equatable {
        /// As teclas na notação dos testes (`2wcwazul<Esc>`).
        public let keys: String
        /// A linha perguntada, contada de 1.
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
