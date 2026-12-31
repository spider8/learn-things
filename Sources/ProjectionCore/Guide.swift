import Foundation
import LearnCore

/// The guided path's cards: before touching the controls, the learner bets on an answer. The
/// technique's name only appears after the bet and the calculation.
package struct Guide: Sendable {
    package struct Card: Decodable, Equatable, Identifiable, Sendable {
        /// The stage's checkpoint id, `globe-1` to `globe-4` in the globe stages, or `return` on
        /// the way back to the board.
        package let id: String
        package let question: String
        /// Progress stores the bet as an index into this list: its order doesn't change. Each
        /// option's place on screen is `order`.
        package let options: [String]
        package let answer: Int
        package let order: [Int]
        /// The calculation that explains the answer, shown after the bet.
        package let why: String
        /// What to tweak to check.
        package let tryThis: [String]
        /// The technique's name.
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
