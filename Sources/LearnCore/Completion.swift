import Foundation

/// A row of the list the editor opens after a dot.
public struct CompletionItem: Equatable, Sendable, Identifiable {
    public enum Kind: Sendable { case method, property, function, variable, type }

    public let name: String
    public let kind: Kind
    /// The whole signature, as in the code: `match(p: Pattern): string | null`.
    public let signature: String
    /// The documentation, as running text and without the `@param` tags; empty when there is none.
    public let doc: String
    /// What goes in place of the partial word, with parentheses when it is a call.
    public let insertion: String
    /// Where the cursor stops, counted in UTF-16 from the start of `insertion`.
    public let caret: Int

    public var id: String { name }

    public init(name: String, kind: Kind, signature: String, doc: String = "", insertion: String? = nil, caret: Int? = nil) {
        self.name = name
        self.kind = kind
        self.signature = signature
        self.doc = doc
        self.insertion = insertion ?? name
        self.caret = caret ?? (self.insertion as NSString).length
    }
}

/// What fits at a position in the code. It is never empty: with nothing to suggest, the completer
/// returns nil.
public struct CompletionList: Equatable, Sendable {
    /// The partial word, which the choice replaces. Right after a dot, it has zero length.
    public let range: NSRange
    public let items: [CompletionItem]

    public init(range: NSRange, items: [CompletionItem]) {
        self.range = range
        self.items = items
    }
}

/// Says what fits at `caret` (UTF-16). `requested` is true when the learner asked with ⌃Space;
/// without a request, there is only a list after a dot. Filtering by the partial word comes already
/// done.
public typealias Completer = @Sendable (_ text: String, _ caret: Int, _ requested: Bool) -> CompletionList?
