import Foundation

/// A history row: an item solved or missed, or a chapter read, with the title in the language.
/// `title` is `nil` when the course no longer knows the item or the screen.
public struct HistoryEntry: Sendable, Equatable, Identifiable {
    public enum Kind: Int, Sendable, Comparable {
        case read, solved, right, missed

        public static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
    }

    public let course: CourseID
    /// The item's id, or the chapter's route when `kind` is `.read`.
    public let target: String
    public let kind: Kind
    public let title: String?
    public let place: String?

    public var id: String { "\(kind.rawValue)/" + StudyLog.key(course, target) }
}

/// A day of history, ready to show.
public struct HistoryDay: Sendable, Equatable, Identifiable {
    public let day: StudyDay
    public let entries: [HistoryEntry]
    public let reviewed: Int
    public let reviewedRight: Int
    public let activityCount: Int

    public var id: StudyDay { day }
}

public enum HistoryTimeline {
    /// The days with study, newest to oldest. In each day, the courses in app order and, in each
    /// course, the chapters read, then the hits and the misses, each group in course order: the
    /// history keeps the day, not the time.
    public static func days(
        _ days: [StudyDay: StudyDayRecord],
        catalogs: [CourseID: [StudyItem]],
        places: [CourseID: [CoursePlace]],
        order: [CourseID]
    ) -> [HistoryDay] {
        let items = catalogs.mapValues { Dictionary($0.enumerated().map { ($1.id, ($0, $1)) }, uniquingKeysWith: { first, _ in first }) }
        let places = places.mapValues { Dictionary($0.enumerated().map { ($1.route, ($0, $1)) }, uniquingKeysWith: { first, _ in first }) }
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return days.filter { !$0.value.isEmpty }.sorted { $0.key > $1.key }.map { day, record in
            var entries: [(at: Int, entry: HistoryEntry)] = []
            for key in record.read {
                guard let (course, route) = split(key) else { continue }
                let (at, place) = places[course]?[route] ?? (.max, nil)
                entries.append((at, HistoryEntry(course: course, target: route, kind: .read, title: place?.title, place: place?.place)))
            }
            for key in record.solved.union(record.missed) {
                guard let (course, id) = split(key) else { continue }
                let (at, item) = items[course]?[id] ?? (.max, nil)
                let kind: HistoryEntry.Kind = if !record.solved.contains(key) {
                    .missed
                } else {
                    item?.review == .inline ? .right : .solved
                }
                entries.append((at, HistoryEntry(course: course, target: id, kind: kind, title: item?.title, place: item?.place)))
            }
            entries.sort {
                let a = rank[$0.entry.course] ?? order.count, b = rank[$1.entry.course] ?? order.count
                if a != b { return a < b }
                if $0.entry.kind != $1.entry.kind { return $0.entry.kind < $1.entry.kind }
                return $0.at != $1.at ? $0.at < $1.at : $0.entry.target < $1.entry.target
            }
            return HistoryDay(day: day, entries: entries.map(\.entry), reviewed: record.reviewed.count,
                              reviewedRight: record.reviewed.subtracting(record.reviewMissed).count,
                              activityCount: record.activityCount)
        }
    }

    /// "rust/variaveis1" → (.rust, "variaveis1"); `nil` for a course the app no longer has.
    static func split(_ key: String) -> (CourseID, String)? {
        guard let slash = key.firstIndex(of: "/"), let course = CourseID(rawValue: String(key[..<slash])) else { return nil }
        return (course, String(key[key.index(after: slash)...]))
    }
}

extension StudyDayRecord {
    /// "3 exercises and questions, 1 chapter, 8 reviews": what was done in a day, in one line.
    public func summary(_ language: AppLanguage) -> String {
        let answered = solved.union(missed).count
        let parts = [
            answered == 0 ? nil : answered == 1
                ? language.t("1 exercise or question", "1 exercício ou pergunta")
                : language.t("\(answered) exercises and questions", "\(answered) exercícios e perguntas"),
            read.isEmpty ? nil : read.count == 1
                ? language.t("1 chapter", "1 capítulo")
                : language.t("\(read.count) chapters", "\(read.count) capítulos"),
            reviewed.isEmpty ? nil : reviewed.count == 1
                ? language.t("1 review", "1 revisão")
                : language.t("\(reviewed.count) reviews", "\(reviewed.count) revisões"),
        ]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

extension StudyDay {
    /// The day of the week, from 0 (Monday) to 6 (Sunday).
    public var weekdayFromMonday: Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let date = utc.date(from: DateComponents(year: year, month: month, day: day))!
        return (utc.component(.weekday, from: date) + 5) % 7
    }

    /// Noon of the day in the given calendar, to format the date.
    public func date(in calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }
}

extension HistoryTimeline {
    /// The last `count` weeks of the calendar, Monday to Sunday, the last one with `today`. The
    /// days after today stay in the grid, so the columns always have seven rows.
    public static func weeks(endingWith today: StudyDay, count: Int) -> [[StudyDay]] {
        let monday = today.adding(days: -today.weekdayFromMonday)
        let first = monday.adding(days: -7 * (count - 1))
        return (0..<count).map { week in
            (0..<7).map { first.adding(days: week * 7 + $0) }
        }
    }
}
