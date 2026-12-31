import Foundation

/// The fixed text of the guide's demos that doesn't come out of the engine: the grammar classes,
/// the "my situation" filter of the comparison and the three error strategies of the production
/// chapter. Lives in `demos.json`, maintained by hand in both languages with the same ids.
public struct DemoContent: Decodable, Sendable {
    public let grammarClasses: GrammarClasses
    public let techniquePicks: TechniquePicks
    public let errorRecovery: [ErrorRecoveryStrategy]

    public static func load(from resources: URL) throws -> DemoContent {
        let data = try Data(contentsOf: resources.appendingPathComponent("demos.json"))
        return try JSONDecoder().decode(DemoContent.self, from: data)
    }
}

/// The map of grammar classes: what defines each one and a grammar that only fits from it on. Each
/// class's region in the drawing stays in the view, keyed by `id`.
public struct GrammarClasses: Decodable, Sendable {
    public struct Class: Decodable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let text: String
        public let grammar: String
    }

    /// What VoiceOver reads for the map.
    public let label: String
    /// From the outer region to the inner one, and the LL(1) band last, as in the SVG.
    public let classes: [Class]
}
