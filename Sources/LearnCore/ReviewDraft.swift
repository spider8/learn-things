import Foundation

/// What the learner wrote redoing an exercise in review, while it has no result. It stays in the
/// course's progress, beside the saved code and without touching it.
public struct ReviewDraft: Codable, Equatable, Sendable {
    public var code: String
    public var hintsShown: Int
    /// Hiding the hints doesn't undo the "hard".
    public var usedHints: Bool

    public init(code: String, hintsShown: Int, usedHints: Bool) {
        self.code = code
        self.hintsShown = hintsShown
        self.usedHints = usedHints
    }
}
