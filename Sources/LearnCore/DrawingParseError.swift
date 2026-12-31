/// What prevents reading a drawing written by hand in a chapter (`memoria`, `cola`, `pastas`,
/// `alinhamento`). The message comes out in the app's language: the reader is the chapter's author.
public struct DrawingParseError: Error, Sendable, CustomStringConvertible {
    /// The block's line, counting from 1; 0 when the error is about the whole drawing.
    public let line: Int
    public let message: String
    let language: AppLanguage

    public var description: String {
        line == 0 ? message : language.t("line \(line): ", "linha \(line): ") + message
    }
}
