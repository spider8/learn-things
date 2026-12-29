import LearnCore
import SwiftUI

/// A marca de capítulo lido na barra lateral.
public struct ReadMark: View {
    @Environment(\.appLanguage) private var language

    public init() {}

    public var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .rowTint(Theme.pass)
            .accessibilityLabel(language.t("read", "lido"))
    }
}

/// O selo "Lido" ao lado do sobrescrito de um capítulo.
public struct ReadPill: View {
    @Environment(\.appLanguage) private var language

    public init() {}

    public var body: some View {
        Pill(text: language.t("Read", "Lido"), color: Theme.pass, symbol: "checkmark")
    }
}

/// O ✓ da barra que marca e desmarca o capítulo aberto.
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
        .help(label)
        .id(label)
    }
}
