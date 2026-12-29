import Foundation
import LearnCore

/// Os cartões do percurso guiado: antes de mexer nos controles, o aluno aposta numa resposta. O
/// nome da técnica só aparece depois da aposta e da conta.
package struct Guide: Sendable {
    package struct Card: Decodable, Equatable, Identifiable, Sendable {
        /// O id do checkpoint da etapa, `globe-1` a `globe-4` nos estágios do globo, ou `return`
        /// na volta para a placa.
        package let id: String
        package let question: String
        /// O progresso guarda a aposta como um índice desta lista: ela não muda de ordem. O lugar de
        /// cada opção na tela é `order`.
        package let options: [String]
        package let answer: Int
        package let order: [Int]
        /// A conta que explica a resposta, mostrada depois da aposta.
        package let why: String
        /// O que mexer para conferir.
        package let tryThis: [String]
        /// O nome da técnica.
        package let name: String

        enum CodingKeys: String, CodingKey {
            case id, question, options, answer, order, why, name
            case tryThis = "try"
        }
    }

    package let cards: [Card]

    package func card(_ id: String) -> Card? { cards.first { $0.id == id } }

    package static func globe(stage: Int) -> String { "globe-\(stage)" }
    package static let back = "return"

    package static func load(from resources: URL, language: AppLanguage) throws -> Guide {
        let url = resources.appendingPathComponent(language.rawValue).appendingPathComponent("guide.json")
        return Guide(cards: try JSONDecoder().decode([Card].self, from: Data(contentsOf: url)))
    }
}
