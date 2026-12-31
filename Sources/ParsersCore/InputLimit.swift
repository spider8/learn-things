import LearnCore

/// The maximum number of characters a guide diagram accepts in its input field. The guide's
/// examples have 5 to 21; the limits leave room to play and keep a large paste from freezing the
/// course by building thousands of steps, each with the whole stack and trees.
public struct InputLimit: Sendable, Hashable {
    public let maxLength: Int

    public init(maxLength: Int) {
        self.maxLength = maxLength
    }

    /// The step-by-step ones (recursive descent, LL(1), LR and Pratt's loop): each step keeps the
    /// stack and trees of the moment.
    public static let stepByStep = InputLimit(maxLength: 60)
    /// The precedence lab builds just one tree.
    public static let prattLab = InputLimit(maxLength: 100)

    public func admits(_ source: String) -> Bool { source.count <= maxLength }

    /// The message for an input past the limit; nil when it fits.
    public func violation(_ source: String, language: AppLanguage) -> String? {
        guard !admits(source) else { return nil }
        return language.t(
            "The input has \(source.count) characters; this diagram takes up to \(maxLength). Shorten it to see the parse.",
            "A entrada tem \(source.count) caracteres; este diagrama aceita até \(maxLength). Encurte-a para ver a análise."
        )
    }

    /// Runs `body` with the input if it fits; otherwise doesn't even call it, and the failure
    /// carries the message.
    public func run<T>(_ source: String, language: AppLanguage, _ body: (String) throws -> T) -> Result<T, GuideEngineError> {
        if let violation = violation(source, language: language) {
            return .failure(GuideEngineError(message: violation))
        }
        do {
            return .success(try body(source))
        } catch let error as GuideEngineError {
            return .failure(error)
        } catch {
            return .failure(GuideEngineError(message: "\(error)"))
        }
    }
}
