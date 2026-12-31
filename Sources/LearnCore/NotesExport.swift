import Foundation

/// The bookmarks and notes in a Markdown file to read outside the app: a `##` per course, in course
/// order, and a `###` per screen, in the course's order, with the bookmarked sections and the note
/// as a quote. A screen the course no longer knows goes at the end of the course, with the raw
/// route.
public enum NotesExport {
    public static func markdown(
        _ pages: [NotedPage], places: [CourseID: [CoursePlace]], courses: [CourseID],
        language: AppLanguage, date: Date
    ) -> String {
        let lang = language
        var out = "# " + lang.t("Bookmarks and Notes", "Marcadores e notas") + "\n\n"
        out += lang.t("Exported from Learn Things on ", "Exportado do Learn Things em ")
            + date.formatted(.dateTime.day().month(.wide).year().locale(lang.locale)) + ".\n"
        for course in courses {
            let mine = pages.filter { $0.course == course }
            guard !mine.isEmpty else { continue }
            let list = places[course] ?? []
            let order = Dictionary(list.enumerated().map { ($1.route, $0) }, uniquingKeysWith: { first, _ in first })
            let sorted = mine.sorted { (order[$0.route] ?? .max, $0.route) < (order[$1.route] ?? .max, $1.route) }
            out += "\n## " + course.title(lang) + "\n"
            for page in sorted {
                out += "\n" + section(page, place: list.first { $0.route == page.route }, language: lang)
            }
        }
        if pages.isEmpty {
            out += "\n" + lang.t("Nothing bookmarked or noted yet.", "Nada marcado nem anotado ainda.") + "\n"
        }
        return out
    }

    private static func section(_ page: NotedPage, place: CoursePlace?, language lang: AppLanguage) -> String {
        let note = page.note
        var out = "### " + (place?.title ?? page.route) + "\n\n"
        var facts: [String] = []
        if let where_ = place?.place { facts.append(where_) }
        if place == nil { facts.append(lang.t("the course no longer has this page", "o curso não tem mais esta tela")) }
        if note.bookmarked { facts.append(lang.t("Bookmarked", "Marcada")) }
        facts.append(lang.t("edited ", "editada em ") + note.modified.formatted(.dateTime.day().month(.abbreviated).year().locale(lang.locale)))
        out += facts.joined(separator: " · ") + "\n"
        if !note.sections.isEmpty {
            let known = place?.sections ?? []
            let order = Dictionary(known.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
            let marked = note.sections.sorted { (order[$0] ?? .max) < (order[$1] ?? .max) }
            out += "\n" + lang.t("Bookmarked sections:", "Seções marcadas:") + "\n\n"
            for anchor in marked {
                out += "- " + (known.first { $0.id == anchor }?.title ?? anchor) + "\n"
            }
        }
        if note.hasText {
            out += "\n" + quote(note.text.trimmingCharacters(in: .whitespacesAndNewlines)) + "\n"
        }
        return out
    }

    /// The text as written, as a quote. A `#` or `>` at the start of a line gets a backslash:
    /// without it, the line would become a heading or a quote inside the quote.
    static func quote(_ text: String) -> String {
        text.components(separatedBy: "\n").map { line in
            let escaped = line.hasPrefix("#") || line.hasPrefix(">") ? "\\" + line : line
            return escaped.isEmpty ? ">" : "> " + escaped
        }
        .joined(separator: "\n")
    }

    /// "Learn Things — marcadores e notas 2026-12-14.md".
    public static func fileName(language: AppLanguage, date: Date) -> String {
        let day = date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        return "Learn Things — " + language.t("bookmarks and notes", "marcadores e notas") + " " + day + ".md"
    }
}
