import Foundation
import LearnCore

public enum ResourceLocator {
    /// `Resources/sql`: o banco de exemplo e uma pasta por idioma.
    public static var directory: URL { LearnResources.directory(for: .sql) }

    /// O conteúdo do curso num idioma: guia, exercícios, labs.
    public static func content(_ language: AppLanguage) -> URL {
        LearnResources.content(.sql, language)
    }
}
