import Foundation
import LearnCore

/// O desafio final do Editor de bolso: um texto e uma sequência de comandos, cada um com uma
/// pergunta de previsão. `tools/editor/challenge.mjs` confere as respostas no Vim.
public struct Challenge: Decodable, Sendable, Equatable {
    public enum Subject: String, Decodable, Sendable {
        /// O que diz a linha `row`.
        case line
        /// Em quantos pedaços está a piece table.
        case pieces
    }

    public struct Step: Decodable, Sendable, Equatable {
        /// As teclas na notação dos testes (`2wcwazul<Esc>`).
        public let keys: String
        /// Sem ele no arquivo, a pergunta é sobre a linha.
        public let asks: Subject?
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
