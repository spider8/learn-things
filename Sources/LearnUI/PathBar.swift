import LearnCore
import SwiftUI

/// What the open screen puts in the toolbar after the path. The path gets the width these buttons leave.
public enum ScreenButton {
    /// A group of icons: Restore, Show solution and Open in Playground, or Mark as read.
    case icons(Int)
    /// A button with symbol, name and shortcut, such as Test.
    case named(String, keys: String = "⌘↩")

    /// Measured in the toolbar, with the space before it.
    var width: CGFloat {
        switch self {
        case .icons(let count): CGFloat(count) * 36 + 16
        case .named(let title, let keys):
            PathFit.width(title, .systemFont(ofSize: NSFont.preferredFont(forTextStyle: .body).pointSize, weight: .medium))
                + PathFit.width(keys, .preferredFont(forTextStyle: .subheadline)) + 70
        }
    }
}

/// The path in the toolbar, the same in every course: the section, the screen's title and, in
/// readings, the position. It is the one that gives way: the counter goes, then the section, the
/// title shortens (`PathFit`) and, where not even a few letters fit, it disappears. The screen
/// shows the same title, and the overflow menu (») would swallow the exercise's buttons.
public struct PathBar: View {
    @Environment(\.appLanguage) private var language
    private let section: String?
    private let shortSection: String?
    private let title: String
    private let counter: String?
    private let limit: CGFloat
    private let key: String
    /// Less than this doesn't even show the start of a word.
    private static let least: CGFloat = 60

    /// - Parameters:
    ///   - shortSection: goes before the title when the section doesn't fit ("Pilha", "HTTP").
    ///   - width: the width that came in `CoursePart.path`.
    ///   - buttons: what the screen puts in the toolbar. The math is only here: with a cap per
    ///     course, a long title
    ///     sent the buttons to ».
    ///   - key: the route. The toolbar only measures an item again if it has a different identity.
    public init(section: String?, shortSection: String? = nil, title: String, counter: String? = nil, width: CGFloat, beside buttons: [ScreenButton] = [], key: String) {
        self.section = section
        self.shortSection = shortSection
        self.title = title
        self.counter = counter
        limit = min(600, buttons.reduce(width) { $0 - $1.width })
        self.key = key
    }

    public var body: some View {
        if limit >= Self.least {
            path
                .help([section, title].compactMap { $0 }.joined(separator: " › "))
                .id("\(Int(limit))-\(key)-\(language.rawValue)-\(title)")
        }
    }

    private var path: some View {
        let fit = PathFit(sections: [section].compactMap { $0 }, title: title, counter: counter, limit: limit)
        let shown = fit == .titleOnly ? [shortSection, title].compactMap { $0 }.joined(separator: " · ") : title
        return CappedWidth(limit: limit) {
            HStack(spacing: 6) {
                if fit != .titleOnly, let section {
                    Text(section).foregroundStyle(Theme.secondary)
                    Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
                }
                Text(shown).fontWeight(.semibold).truncationMode(.tail).layoutPriority(1)
                if fit == .whole, let counter {
                    Text(counter)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                        .padding(.leading, 4)
                        .fixedSize()
                }
            }
            .font(.body)
            .lineLimit(1)
            .padding(.horizontal, 6)
        }
    }
}
