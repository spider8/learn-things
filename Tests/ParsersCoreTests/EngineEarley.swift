import LearnCore
@testable import ParsersCore

/// O Earley do motor em JavaScript, que o guia da web usava. O app desenha `EarleyTrace`; este
/// ficou como segunda opinião, escrita por outra mão.
struct EngineEarley: Decodable {
    struct Item: Decodable {
        let lhs: String
        let rhs: [String]
        let dot: Int
        let origin: Int
        let ways: Int
        var isComplete: Bool { dot == rhs.count }
    }

    let sets: [[Item]]
    let accepted: Bool

    @MainActor static func run(_ source: String) throws -> EngineEarley {
        let engine = try GuideEngine(language: .en)
        // O motor guarda só o índice da regra em cada item; aqui ela vira lhs e rhs.
        engine.define("""
        function __earley(words) {
          const r = Engine.earley(words);
          const item = ({ r: rule, dot, origin, ways }) => ({ lhs: r.rules[rule][0], rhs: r.rules[rule][1], dot, origin, ways });
          return { accepted: r.accepted, sets: r.sets.map((set) => set.map(item)) };
        }
        """)
        let words = source.split(whereSeparator: \.isWhitespace).map(String.init)
        return try engine.evaluate("__earley(\(GuideEngine.literal(words)))")
    }
}
