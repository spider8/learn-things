import Foundation
import Testing
import LearnCore
@testable import SQLCore

struct SearchTests {
    @Test(arguments: AppLanguage.allCases)
    func documentsFollowTheGuideAndThePractice(_ language: AppLanguage) throws {
        let content = ResourceLocator.content(language)
        let guide = try Guide.load(from: content)
        let book = try ExerciseBook.load(from: content)
        let documents = SQLSearch.documents(language)

        let sections = documents.filter { $0.kind == .section }
        #expect(sections.map(\.target.anchor) == guide.ordered.flatMap { $0.sections.map(\.id) })
        // Only a section that has nothing but exercises and questions, which have their own
        // document, ends up without text.
        let onlyExercises = Set(guide.chapters.flatMap(\.sections).filter { section in
            section.blocks.allSatisfy { if case .exercise = $0 { true } else if case .quiz = $0 { true } else { false } }
        }.map(\.id))
        #expect(sections.filter { $0.text.isEmpty }.compactMap(\.target.anchor).allSatisfy(onlyExercises.contains))
        for document in documents where document.target.route.hasPrefix("chapter:") {
            let chapter = try #require(guide.chapter(id: String(document.target.route.dropFirst("chapter:".count))))
            let anchor = try #require(document.target.anchor)
            #expect(chapter.sections.contains { $0.id == anchor } || chapter.exercises.contains { $0.id == anchor }
                    || chapter.quizzes.contains { $0.id == anchor }, "\(anchor)")
        }
        #expect(documents.filter { $0.kind == .question }.count == guide.chapters.flatMap(\.quizzes).count)
        let practice = documents.filter { !$0.target.route.hasPrefix("chapter:") }
        #expect(practice.map(\.target.route) == book.exercises.map { "exercise:" + $0.id })
        #expect(practice.allSatisfy { !$0.text.isEmpty && $0.place?.isEmpty == false })
    }

    @Test(arguments: AppLanguage.allCases)
    func leavesHintsSolutionsAndExplanationsOut(_ language: AppLanguage) throws {
        let content = ResourceLocator.content(language)
        let guide = try Guide.load(from: content)
        let book = try ExerciseBook.load(from: content)
        let texts = SQLSearch.documents(language).map(\.text).joined(separator: "\n") as NSString
        let exercises = guide.chapters.flatMap(\.exercises)
        let secrets = exercises.flatMap(\.hints) + guide.chapters.flatMap(\.quizzes).map(\.why) + book.exercises.flatMap(\.hints)
        // A command the guide itself shows in an example, a code block or a statement may also be
        // an exercise's hint or solution: it is already on the page, and doesn't count.
        let shown = (guide.chapters.flatMap(\.sections).flatMap(\.blocks).flatMap(Self.code) + exercises.map { RichText.plain($0.task) })
            .joined(separator: "\n") as NSString
        let leaked = (secrets.map(RichText.plain) + (exercises.map(\.solution) + book.exercises.map(\.solution)))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 20 && texts.range(of: $0, options: .literal).location != NSNotFound
                && shown.range(of: $0, options: .literal).location == NSNotFound }
        #expect(leaked == [])
    }

    private static func code(_ block: GuideBlock) -> [String] {
        switch block {
        case .code(_, _, let text): [text]
        case .example(let example): [example.sql]
        case .callout(_, _, _, let blocks): blocks.flatMap(code)
        default: []
        }
    }

    /// The case that motivated the search: the section that explains SKIP LOCKED comes first.
    @Test(arguments: AppLanguage.allCases)
    func skipLockedFindsTheSectionThatExplainsIt(_ language: AppLanguage) throws {
        let index = SearchIndex([(.sql, SQLSearch.documents(language))])
        let first = try #require(index.search(SearchQuery("skip locked")).first)
        #expect(first.document.target == SearchTarget(route: "chapter:c20", anchor: "c20-5"))
    }
}
