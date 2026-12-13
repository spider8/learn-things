import LearnCore
import SwiftUI

/// O que as telas de um curso pedem ao app: trocar de curso, voltar às Boas-vindas, trocar o idioma.
public struct LibraryActions: Sendable {
    public var current: CourseID?
    public var language: AppLanguage
    public var open: @MainActor @Sendable (CourseID?) -> Void
    public var setLanguage: @MainActor @Sendable (AppLanguage) -> Void

    public init(
        current: CourseID?,
        language: AppLanguage,
        open: @escaping @MainActor @Sendable (CourseID?) -> Void,
        setLanguage: @escaping @MainActor @Sendable (AppLanguage) -> Void
    ) {
        self.current = current
        self.language = language
        self.open = open
        self.setLanguage = setLanguage
    }

    static let inert = LibraryActions(current: nil, language: .en, open: { _ in }, setLanguage: { _ in })
}

public extension EnvironmentValues {
    @Entry var library = LibraryActions.inert
}
