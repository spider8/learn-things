import LearnCore
import SwiftUI

/// The open screen's bookmarked sections, and how to bookmark another. The app sets them around the
/// course (the bookmarks are its own, in `notes.json`); the reader only draws the button on the
/// heading.
public struct SectionMarks {
    public let marked: Set<String>
    public let toggle: @MainActor (String) -> Void

    public init(marked: Set<String>, toggle: @escaping @MainActor (String) -> Void) {
        self.marked = marked
        self.toggle = toggle
    }
}

public extension EnvironmentValues {
    /// `nil` outside a course screen: headings get no button.
    @Entry var sectionMarks: SectionMarks? = nil
    /// The anchor of each heading in the open Markdown (`CourseSection.anchors`), set by the
    /// chapter or the reading. A statement's `MarkdownText` doesn't have it, and its headings get
    /// no button.
    @Entry var sectionAnchors: [String: String] = [:]
    /// Where the open reading's headings record that they passed the top of the scroll.
    @Entry var readingPlace: ReadingPlace?
    /// The open course's routes with a bookmark on the screen or on a section, for the sidebar.
    @Entry var bookmarkedRoutes: Set<String> = []
}

/// Which section of the reading the learner is in. Only the panel's table of contents observes it:
/// scrolling doesn't redraw the reading.
@MainActor
@Observable
public final class ReadingPlace {
    private(set) var passed: Set<String> = []

    public init() {}

    /// The open reading's one, set by `tracksReading`: the panel beside it doesn't receive its environment.
    @MainActor
    @Observable
    final class Open {
        static let shared = Open()
        var place: ReadingPlace?
    }

    /// In the open reading, the last of `headings` that passed the top; nil at its start.
    public static func current(of headings: [String]) -> String? {
        Open.shared.place.flatMap { $0.heading(of: headings, in: headings) }
    }

    public func mark(_ heading: String, passed isPassed: Bool) {
        if isPassed { passed.insert(heading) } else { passed.remove(heading) }
    }

    /// The heading of `translation` at the position of the last of `headings` that passed; nil at
    /// the start of the reading.
    public func heading(of headings: [String], in translation: [String]) -> String? {
        guard let index = headings.lastIndex(where: passed.contains), translation.indices.contains(index) else { return nil }
        return translation[index]
    }
}

public extension View {
    /// A section's heading with the button to bookmark it on the right: it appears on mouse hover,
    /// and stays always, filled, with the section bookmarked. With no anchor or outside a course
    /// screen, just the heading.
    func sectionBookmark(_ anchor: String?) -> some View {
        modifier(SectionBookmark(anchor: anchor))
    }
}

private struct SectionBookmark: ViewModifier {
    @Environment(\.sectionMarks) private var marks
    @Environment(\.appLanguage) private var lang
    @State private var hovering = false
    let anchor: String?

    func body(content: Content) -> some View {
        if let anchor, let marks {
            let marked = marks.marked.contains(anchor)
            let name = marked ? lang.t("Remove Section Bookmark", "Tirar marcador da seção") : lang.t("Bookmark Section", "Marcar a seção")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // Invisible, the button doesn't exist for VoiceOver: the action goes on the heading.
                content.accessibilityAction(named: name) { marks.toggle(anchor) }
                Button { marks.toggle(anchor) } label: {
                    Image(systemName: marked ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(marked ? Color.accentColor : Theme.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(marked || hovering ? 1 : 0)
                .help(marked ? lang.t("Remove the section's bookmark", "Tirar o marcador da seção")
                             : lang.t("Bookmark this section", "Marcar esta seção"))
                .accessibilityLabel(name)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .contextMenu { Button(name) { marks.toggle(anchor) } }
            .onHover { hovering = $0 }
        } else {
            content
        }
    }
}

/// The bookmark of a row in a course's sidebar: the screen or one of its sections is bookmarked.
public struct SidebarBookmark: View {
    @Environment(\.bookmarkedRoutes) private var routes
    @Environment(\.appLanguage) private var lang
    let route: String

    public init(route: String) {
        self.route = route
    }

    public var body: some View {
        if routes.contains(route) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: 10))
                .rowTint(Theme.secondary)
                .accessibilityLabel(lang.t("Bookmarked", "Com marcador"))
        }
    }
}
