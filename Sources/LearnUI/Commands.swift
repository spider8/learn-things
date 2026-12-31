import LearnCore
import SwiftUI

/// An open course's menu for the app's menu bar, which asks `CourseHost` for it (`screenMenu` and
/// `courseMenus`). It comes from the course state, not from focus: a focused value only reaches the
/// bar with the app in front.
public struct MenuContent {
    public struct Item {
        public let title: String
        public let shortcut: KeyboardShortcut?
        public let enabled: Bool
        public let action: @MainActor () -> Void
        /// A separator before this item.
        public let startsGroup: Bool

        public init(_ title: String, shortcut: KeyboardShortcut? = nil, enabled: Bool = true, startsGroup: Bool = false, action: @escaping @MainActor () -> Void) {
            self.title = title
            self.shortcut = shortcut
            self.enabled = enabled
            self.startsGroup = startsGroup
            self.action = action
        }
    }

    /// "Exercise", "Checkpoint", "Playground": the menu's name.
    public let title: String
    public let items: [Item]

    public init(title: String, items: [Item]) {
        self.title = title
        self.items = items
    }

    /// The menu while a reading is open: just Previous and Next, which the app adds. Without a ⌘↩
    /// item, the shortcut still belongs to the chapter's code.
    public static func chapter(_ lang: AppLanguage) -> MenuContent {
        MenuContent(title: lang.t("Chapter", "Capítulo"), items: [])
    }

    /// The item of this menu that plays the role of `other`: the one with the same shortcut or,
    /// without a shortcut, the one with the same name. macOS only rebuilds the items when the menu
    /// opens, so the ⌘↩ pressed now may still be the previous screen's: the press runs the current
    /// item.
    public func current(_ other: Item) -> Item? {
        items.first { $0.enabled && (other.shortcut == nil ? $0.title == other.title : $0.shortcut == other.shortcut) }
    }
}

public extension KeyboardShortcut {
    static let run = KeyboardShortcut(.return, modifiers: .command)
    /// The ⌘. that stops, as in the rest of macOS.
    static let stop = KeyboardShortcut(".", modifiers: .command)
    static let previous = KeyboardShortcut("[", modifiers: .command)
    static let next = KeyboardShortcut("]", modifiers: .command)
}
