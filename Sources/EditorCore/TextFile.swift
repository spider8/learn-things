import Foundation
import LearnCore

/// A text file opened in the pocket editor, which works on a copy of it.
public enum TextFile {
    /// The largest file the pocket editor opens: the page keeps the text at each key on the tape.
    public static let limit = 512 * 1024

    public enum Failure: Error, Equatable {
        case unreadable, tooLarge, notText

        public func message(_ language: AppLanguage) -> String {
            switch self {
            case .unreadable: language.t("Could not read the file.", "Não deu para ler o arquivo.")
            case .tooLarge: language.t("The file is larger than 512 KB, more than the Pocket Editor opens.",
                                       "O arquivo passa de 512 KB, mais do que o Editor de bolso abre.")
            case .notText: language.t("The file is not UTF-8 text.", "O arquivo não é texto em UTF-8.")
            }
        }
    }

    /// The text in UTF-8, with Windows and old Mac line breaks replaced by `\n`.
    public static func read(_ url: URL) -> Result<String, Failure> {
        guard let data = try? Data(contentsOf: url) else { return .failure(.unreadable) }
        guard data.count <= limit else { return .failure(.tooLarge) }
        guard let text = String(data: data, encoding: .utf8), !text.contains("\u{0}") else { return .failure(.notText) }
        return .success(text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n"))
    }
}
