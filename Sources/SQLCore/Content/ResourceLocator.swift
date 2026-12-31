import Foundation
import LearnCore

public enum ResourceLocator {
    /// `Resources/sql`: the sample database and one folder per language.
    public static var directory: URL { LearnResources.directory(for: .sql) }

    /// The course content in one language: guide, exercises, labs.
    public static func content(_ language: AppLanguage) -> URL {
        LearnResources.content(.sql, language)
    }
}
