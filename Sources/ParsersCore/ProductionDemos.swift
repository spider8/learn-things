// Os dados fixos de "Três estratégias para o mesmo arquivo", copiados do initErr do guia da web.
// Vêm de demos.json.

/// Uma das três estratégias do diagrama "Três estratégias para o mesmo arquivo".
public struct ErrorRecoveryStrategy: Decodable, Sendable, Identifiable {
    /// Como o original marca cada trecho da fonte.
    public enum Mark: String, Decodable, Sendable {
        /// Onde o erro foi detectado (sublinhado).
        case bad
        /// Tokens descartados pela recuperação (riscados).
        case skipped
        /// O que nem chegou a ser analisado (apagado).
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
    /// `nil` quando a análise parou sem árvore.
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
