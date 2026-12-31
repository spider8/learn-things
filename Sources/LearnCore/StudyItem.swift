import Foundation

/// A course item as the journal shows it outside the course: the title, where it is and how it
/// comes back in review. Each course delivers its own (`CourseEntry.items`), off the main thread.
public struct StudyItem: Sendable, Equatable, Identifiable {
    public enum Review: Sendable, Hashable {
        /// Answered on the review screen itself: the SQL questions and the predictions.
        case inline
        /// Redone in the course, from the starter code.
        case redo
        /// Doesn't come back: the TCP checkpoints (they take hours) and exercises without a grader.
        case never
    }

    public let id: String
    public let title: String
    /// The chapter or part the item is in, already in the language; `nil` where there is none.
    public let place: String?
    public let review: Review

    public init(id: String, title: String, place: String? = nil, review: Review) {
        self.id = id
        self.title = title
        self.place = place
        self.review = review
    }
}

/// A course screen that can be opened: chapter, reading, exercise, checkpoint or tool. History and
/// notes keep only the route and look up the title here, in the language.
public struct CoursePlace: Sendable, Equatable {
    /// As in `-route`: "chapter:c20", "exercise:variaveis1", "welcome".
    public let route: String
    public let title: String
    /// The part of the course the screen is in, already in the language; `nil` where the title is enough.
    public let place: String?
    /// The sections that can be bookmarked on the screen, in its order: those of a chapter or a reading.
    public let sections: [CourseSection]

    public init(route: String, title: String, place: String? = nil, sections: [CourseSection] = []) {
        self.route = route
        self.title = title
        self.place = place
        self.sections = sections
    }
}

/// A section of a chapter or a reading, which gets its own bookmark.
public struct CourseSection: Sendable, Equatable {
    /// The anchor kept in the bookmark, the same in both languages: the section id in SQL
    /// ("c20-5"), the heading's in Parsers, the position of the `##` in the code courses and in TCP
    /// ("s4"), because the heading text changes with the language.
    public let id: String
    public let title: String
    /// What `CourseHost.open(route:anchor:)` receives to scroll to the section: the heading text in
    /// the code courses and in TCP, the id itself in the others.
    public let jump: String

    public init(id: String, title: String, jump: String? = nil) {
        self.id = id
        self.title = title
        self.jump = jump ?? id
    }

    /// The `## ` sections of a Markdown (code courses and TCP readings), by position.
    public static func markdown(_ text: String) -> [CourseSection] {
        SearchText.sections(text).compactMap(\.heading).enumerated().map { index, heading in
            CourseSection(id: "s\(index + 1)", title: SearchText.plain(heading), jump: heading)
        }
    }

    /// The anchor of each heading, for the reader that draws the Markdown to put the bookmark on
    /// the right heading. With two equal headings, the first one counts.
    public static func anchors(_ text: String) -> [String: String] {
        Dictionary(markdown(text).map { ($0.jump, $0.id) }, uniquingKeysWith: { first, _ in first })
    }
}

/// A weak spot: an item from a course's catalog with what the journal knows about it.
public struct WeakSpot: Sendable, Equatable, Identifiable {
    public let course: CourseID
    public let item: StudyItem
    public let entry: StudyEntry

    public init(course: CourseID, item: StudyItem, entry: StudyEntry) {
        self.course = course
        self.item = item
        self.entry = entry
    }

    public var id: String { StudyLog.key(course, item.id) }

    /// Why the item is weak, already in the language.
    public func reason(_ language: AppLanguage) -> String {
        if entry.missed > 0 {
            return entry.missed == 1
                ? language.t("answered wrong", "respondeu errado")
                : language.t("answered wrong \(entry.missed) times", "respondeu errado \(entry.missed) vezes")
        }
        return entry.help == .solution
            ? language.t("saw the solution", "viu a solução")
            : language.t("used hints", "usou dicas")
    }

    /// The courses' weak spots, in the order of the courses and of each catalog: first the ones
    /// where the learner saw the solution or got it wrong, then the ones where they only used
    /// hints. Only items that come back in review go in: an item leaves the list by being answered
    /// right there, and a TCP checkpoint would stay forever.
    public static func list(entries: [String: StudyEntry], catalogs: [(CourseID, [StudyItem])]) -> [WeakSpot] {
        let all = catalogs.flatMap { course, items in
            items.compactMap { item -> WeakSpot? in
                guard item.review != .never,
                      let entry = entries[StudyLog.key(course, item.id)], entry.isWeak else { return nil }
                return WeakSpot(course: course, item: item, entry: entry)
            }
        }
        let strong = all.filter { $0.entry.missed > 0 || $0.entry.help == .solution }
        let mild = all.filter { !($0.entry.missed > 0 || $0.entry.help == .solution) }
        return strong + mild
    }
}
