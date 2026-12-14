import LearnCore
import SwiftUI

/// O que as telas de um curso pedem ao app: trocar de curso ou voltar às Boas-vindas.
public struct LibraryActions: Sendable {
    public var language: AppLanguage
    public var open: @MainActor @Sendable (CourseID?) -> Void

    public init(language: AppLanguage, open: @escaping @MainActor @Sendable (CourseID?) -> Void) {
        self.language = language
        self.open = open
    }

    static let inert = LibraryActions(language: .en, open: { _ in })
}

public extension EnvironmentValues {
    @Entry var library = LibraryActions.inert
}
