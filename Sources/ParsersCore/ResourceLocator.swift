import Foundation
import LearnCore

public enum ResourceLocator {
    /// `Resources/parsers`: `js/` e uma pasta por idioma.
    public static var rootDirectory: URL { LearnResources.directory(for: .parsers) }

    /// O conteúdo num idioma (`en/` ou `pt/`).
    public static func directory(for language: AppLanguage) -> URL {
        LearnResources.content(.parsers, language)
    }

    /// O runtime JavaScript e o motor dos diagramas (`js/`).
    public static var jsDirectory: URL { rootDirectory.appendingPathComponent("js") }
}
