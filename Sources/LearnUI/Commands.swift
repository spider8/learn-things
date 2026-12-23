import LearnCore
import SwiftUI

/// Um menu que o curso aberto publica para a barra de menus do app.
///
/// - `exerciseMenu`: o exercício, checkpoint ou rascunho da tela aberta. Fora dela o menu fica
///   desligado e o ⌘↩ passa adiante, para o editor ou o botão da tela.
/// - `courseMenus`: os menus próprios do curso enquanto ele está aberto (o Navegar do Parsers,
///   o Rede do TCP, o Navegar e o Banco do SQL). No máximo dois.
public struct MenuContent {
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
    @Entry var exerciseMenu: MenuContent?
    @Entry var courseMenus: [MenuContent]?
    /// `false` nas telas que não exibem o painel da direita (ex.: Visão geral de SQL/Parsers).
    @Entry var hasInspector: Bool?
}

public extension KeyboardShortcut {
    static let run = KeyboardShortcut(.return, modifiers: .command)
    /// O ⌘. que interrompe, como no resto do macOS.
    static let stop = KeyboardShortcut(".", modifiers: .command)
    static let previous = KeyboardShortcut("[", modifiers: .command)
    static let next = KeyboardShortcut("]", modifiers: .command)
}
