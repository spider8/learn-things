import LearnCore
import SwiftUI

/// Os itens do menu Exercício. Cada curso publica os da tela aberta (exercício, checkpoint) com
/// `.focusedSceneValue(\.exerciseMenu, …)`; fora dela o menu fica desligado e o ⌘↩ passa adiante.
public struct ExerciseMenu {
    public struct Item {
        public let title: String
        public let shortcut: KeyboardShortcut?
        public let enabled: Bool
        public let action: @MainActor () -> Void
        /// Um separador antes deste item.
        public let startsGroup: Bool

        public init(_ title: String, shortcut: KeyboardShortcut? = nil, enabled: Bool = true, startsGroup: Bool = false, action: @escaping @MainActor () -> Void) {
            self.title = title
            self.shortcut = shortcut
            self.enabled = enabled
            self.startsGroup = startsGroup
            self.action = action
        }
    }

    /// "Exercício", "Checkpoint", "Rascunho": o nome do menu.
    public let title: String
    public let items: [Item]

    public init(title: String, items: [Item]) {
        self.title = title
        self.items = items
    }
}

public extension FocusedValues {
    @Entry var exerciseMenu: ExerciseMenu?
}

public extension KeyboardShortcut {
    static let run = KeyboardShortcut(.return, modifiers: .command)
    static let previous = KeyboardShortcut("[", modifiers: .command)
    static let next = KeyboardShortcut("]", modifiers: .command)
}
