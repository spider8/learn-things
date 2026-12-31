// The fixed data of "Three strategies for the same file", copied from the web guide's initErr. They
// come from demos.json.

/// One of the three strategies of the "Three strategies for the same file" diagram.
public struct ErrorRecoveryStrategy: Decodable, Sendable, Identifiable {
    /// How the original marks each passage of the source.
    public enum Mark: String, Decodable, Sendable {
        /// Where the error was detected (underlined).
        case bad
        /// Tokens discarded by recovery (struck through).
        case skipped
        /// What didn't even get parsed (dimmed).
        case unread
    }

    public struct Run: Decodable, Sendable, Hashable {
        public let text: String
        public let mark: Mark?
    }

    public let id: Int
    public let name: String
    public let source: [Run]
    public let diagnostics: [String]
    /// `nil` when parsing stopped with no tree.
    public let tree: GuideTree?
    public let note: String

    private enum CodingKeys: String, CodingKey { case id, name, source, diagnostics, tree, note }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        source = try c.decode([Run].self, forKey: .source)
        diagnostics = try c.decode([String].self, forKey: .diagnostics)
        tree = try c.decodeIfPresent(TreeSketch.self, forKey: .tree)?.numbered
        note = try c.decode(String.self, forKey: .note)
    }
}
