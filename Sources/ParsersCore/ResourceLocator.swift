import Foundation
import LearnCore

public enum ResourceLocator {
    /// `Resources/parsers`: `js/` and one folder per language.
    public static var rootDirectory: URL { LearnResources.directory(for: .parsers) }

    /// The content in one language (`en/` or `pt/`).
    public static func directory(for language: AppLanguage) -> URL {
        LearnResources.content(.parsers, language)
    }

    /// The JavaScript runtime and the diagram engine (`js/`).
    public static var jsDirectory: URL { rootDirectory.appendingPathComponent("js") }
}
