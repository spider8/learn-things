import Foundation
import LearnCore

/// What global search looks for in SQL: each guide section, which opens the chapter scrolled to it;
/// the guide's exercises and questions, each in its place in the chapter; and the practice
/// exercises. Solutions, hints, checks, and the explanations of the questions are left out.
public enum SQLSearch {
    public static func documents(_ language: AppLanguage) -> [SearchDocument] {
        let content = ResourceLocator.content(language)
        var documents: [SearchDocument] = []
        if let guide = try? Guide.load(from: content) {
            for chapter in guide.ordered {
                let place = "\(chapter.num). \(chapter.title)"
                let route = "chapter:" + chapter.id
                for (i, section) in chapter.sections.enumerated() {
                    let lede = i == 0 && !chapter.lede.isEmpty ? [RichText.plain(chapter.lede)] : []
                    documents.append(SearchDocument(kind: .section, title: section.title, place: place,
                                                    text: (lede + section.blocks.map(text)).filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                                    target: SearchTarget(route: route, anchor: section.id)))
                }
                documents += chapter.exercises.map {
                    SearchDocument(kind: .exercise, title: $0.title, place: place, text: RichText.plain($0.task),
                                   target: SearchTarget(route: route, anchor: $0.id))
                }
                documents += chapter.quizzes.map {
                    SearchDocument(kind: .question, title: RichText.plain($0.question), place: place, text: "",
                                   target: SearchTarget(route: route, anchor: $0.id))
                }
            }
        }
        if let book = try? ExerciseBook.load(from: content) {
            documents += book.exercises.map { exercise in
                let module = book.modules.indices.contains(exercise.module) ? book.modules[exercise.module] : nil
                return SearchDocument(kind: .exercise, title: exercise.title,
                                      place: [language.t("Practice", "Prática"), module].compactMap { $0 }.joined(separator: " · "),
                                      text: RichText.plain(exercise.summary), target: SearchTarget(route: "exercise:" + exercise.id))
            }
        }
        return documents
    }

    /// The text of a section's block. Exercises and questions have their own document.
    private static func text(_ block: GuideBlock) -> String {
        switch block {
        case .prose(let html), .quote(let html): RichText.plain(html)
        case .heading(_, let text, _): RichText.plain(text)
        case .definitions(let items): items.map { RichText.plain($0.term) + ": " + RichText.plain($0.html) }.joined(separator: "\n")
        case .code(_, let caption, let text): [caption, text].compactMap { $0 }.joined(separator: "\n")
        case .table(let table): ([table.head] + table.rows).map { $0.map(RichText.plain).joined(separator: " ") }.joined(separator: "\n")
        case .figure(_, let label, let caption): [label, caption].compactMap { $0.map(RichText.plain) }.joined(separator: " ")
        case .drawing(_, let title, let caption): title + "\n" + RichText.plain(caption)
        case .callout(_, _, let title, let blocks): ([title] + blocks.map(text)).filter { !$0.isEmpty }.joined(separator: "\n")
        case .example(let example): example.title + "\n" + example.sql
        case .lab(_, let title): title
        case .exercise, .quiz: ""
        }
    }
}
