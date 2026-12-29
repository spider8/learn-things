import LearnCore
import SwiftUI

/// Um menu do curso aberto para a barra de menus do app, que o pede ao `CourseHost`
/// (`screenMenu` e `courseMenus`). Sai do estado do curso, e não do foco: um valor de foco só chega
/// à barra com o app na frente.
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

    /// O menu enquanto uma leitura está aberta: só o Anterior e o Próximo, que o app põe. Sem um item
    /// ⌘↩, o atalho continua do código do capítulo.
    public static func chapter(_ lang: AppLanguage) -> MenuContent {
        MenuContent(title: lang.t("Chapter", "Capítulo"), items: [])
    }

    /// O item deste menu que faz o papel de `other`: o do mesmo atalho ou, sem atalho, o do mesmo nome.
    /// O macOS só refaz os itens quando o menu abre, então o ⌘↩ apertado agora ainda pode ser o da
    /// tela anterior: quem aperta executa o item de agora.
    public func current(_ other: Item) -> Item? {
        items.first { $0.enabled && (other.shortcut == nil ? $0.title == other.title : $0.shortcut == other.shortcut) }
    }
}

public extension KeyboardShortcut {
    static let run = KeyboardShortcut(.return, modifiers: .command)
    /// O ⌘. que interrompe, como no resto do macOS.
    static let stop = KeyboardShortcut(".", modifiers: .command)
    static let previous = KeyboardShortcut("[", modifiers: .command)
    static let next = KeyboardShortcut("]", modifiers: .command)
}
