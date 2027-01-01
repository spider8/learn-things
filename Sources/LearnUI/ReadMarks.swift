import LearnCore
import SwiftUI

/// The read chapter mark in the sidebar.
public struct ReadMark: View {
    @Environment(\.appLanguage) private var language

    public init() {}

    public var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .rowTint(Theme.pass)
            .accessibilityLabel(language.t("read", "lido"))
            // The ✓ symbols come with the selected trait, and a read chapter sounded like the open one.
            .accessibilityRemoveTraits(.isSelected)
    }
}

/// The "Lido" badge next to a chapter's overline.
public struct ReadPill: View {
    @Environment(\.appLanguage) private var language

    public init() {}

    public var body: some View {
        Pill(text: language.t("Read", "Lido"), color: Theme.pass, symbol: "checkmark")
    }
}

/// The toolbar ✓ that marks and unmarks the open chapter.
public struct ReadToggle: View {
    private let isRead: Bool
    private let language: AppLanguage
    private let set: (Bool) -> Void

    public init(isRead: Bool, language: AppLanguage, set: @escaping (Bool) -> Void) {
        self.isRead = isRead
        self.language = language
        self.set = set
    }

    public var body: some View {
        let label = isRead ? language.t("Mark as unread", "Desmarcar como lido") : language.t("Mark as read", "Marcar como lido")
        Button { set(!isRead) } label: {
            Label(label, systemImage: isRead ? "checkmark.circle.fill" : "checkmark.circle")
                .foregroundStyle(isRead ? AnyShapeStyle(Theme.pass) : AnyShapeStyle(.primary))
        }
        .labelStyle(.iconOnly)
        .accessibilityLabel(label)
        .accessibilityRemoveTraits(.isSelected)
        .help(label)
        .id(label)
    }
}
