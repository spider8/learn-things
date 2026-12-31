import Foundation
import Observation

/// The bookmark and note of a course screen, and the sections bookmarked in it. Any of them can be
/// missing; with none, the screen leaves the file.
public struct PageNote: Codable, Equatable, Sendable {
    public var bookmarked: Bool
    /// The anchors of the bookmarked sections (`CourseSection.id`), in the order they were bookmarked.
    public var sections: [String]
    public var text: String
    public var created: Date
    public var modified: Date

    /// The note counts as written when it has something besides spaces.
    public var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var isEmpty: Bool { !bookmarked && sections.isEmpty && !hasText }
    /// The screen or one of its sections has a bookmark: it is what the course sidebar shows.
    public var hasBookmark: Bool { bookmarked || !sections.isEmpty }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bookmarked = try c.decodeIfPresent(Bool.self, forKey: .bookmarked) ?? false
        sections = try c.decodeIfPresent([String].self, forKey: .sections) ?? []
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? .distantPast
        modified = try c.decodeIfPresent(Date.self, forKey: .modified) ?? created
    }

    init(at date: Date) {
        bookmarked = false
        sections = []
        text = ""
        created = date
        modified = date
    }
}

/// A screen with a bookmark or note, for the lists.
public struct NotedPage: Sendable, Equatable, Identifiable {
    public let course: CourseID
    public let route: String
    public let note: PageNote

    public var id: String { StudyLog.key(course, route) }
}

/// The courses' bookmarks and notes: `Application Support/LearnThings/notes.json`, a single file
/// for both languages, because the routes are the same. Resetting a course erases nothing here.
@MainActor
@Observable
public final class PageNotes {
    struct State: Codable {
        var pages: [String: PageNote] = [:]

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            pages = try c.decodeIfPresent([String: PageNote].self, forKey: .pages) ?? [:]
        }
    }

    /// By the journal key: "sql/chapter:c20".
    public private(set) var pages: [String: PageNote]
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let now: () -> Date

    public init(url: URL, now: @escaping () -> Date = Date.init) {
        file = ProgressFile(url: url)
        pages = (file.load() ?? State()).pages.filter { !$0.value.isEmpty }
        self.now = now
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/notes.json")
    }

    public func note(_ course: CourseID, _ route: String) -> PageNote? {
        pages[StudyLog.key(course, route)]
    }

    public func toggleBookmark(_ course: CourseID, _ route: String) {
        change(course, route) { $0.bookmarked.toggle() }
    }

    public func setBookmarked(_ bookmarked: Bool, _ course: CourseID, _ route: String) {
        guard note(course, route)?.bookmarked ?? false != bookmarked else { return }
        change(course, route) { $0.bookmarked = bookmarked }
    }

    public func toggleSection(_ anchor: String, _ course: CourseID, _ route: String) {
        change(course, route) { note in
            if let index = note.sections.firstIndex(of: anchor) { note.sections.remove(at: index) } else { note.sections.append(anchor) }
        }
    }

    /// The course screens bookmarked on the screen or on a section, by route.
    public func bookmarkedRoutes(_ course: CourseID) -> Set<String> {
        let prefix = course.rawValue + "/"
        return Set(pages.compactMap { key, note in
            key.hasPrefix(prefix) && note.hasBookmark ? String(key.dropFirst(prefix.count)) : nil
        })
    }

    /// The text as typed; only spaces counts as erased.
    public func setText(_ text: String, _ course: CourseID, _ route: String) {
        guard note(course, route)?.text ?? "" != text else { return }
        change(course, route) { $0.text = text }
    }

    /// How many rows the Bookmarks and notes page has: each bookmarked or annotated screen, and
    /// each bookmarked section.
    public var itemCount: Int {
        pages.values.reduce(0) { $0 + ($1.bookmarked || $1.hasText ? 1 : 0) + $1.sections.count }
    }

    /// The screens with a bookmark or note, most recently edited first.
    public var all: [NotedPage] {
        pages.compactMap { key, note in
            guard let slash = key.firstIndex(of: "/"), let course = CourseID(rawValue: String(key[..<slash])) else { return nil }
            return NotedPage(course: course, route: String(key[key.index(after: slash)...]), note: note)
        }
        .sorted { $0.note.modified != $1.note.modified ? $0.note.modified > $1.note.modified : $0.id < $1.id }
    }

    public func flush() { file.flush() }

    private func change(_ course: CourseID, _ route: String, _ edit: (inout PageNote) -> Void) {
        let key = StudyLog.key(course, route)
        let date = now()
        var note = pages[key] ?? PageNote(at: date)
        edit(&note)
        note.modified = date
        pages[key] = note.isEmpty ? nil : note
        var state = State()
        state.pages = pages
        file.save(state)
    }
}
