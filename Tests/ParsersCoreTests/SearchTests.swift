import Foundation
import Testing
import LearnCore
@testable import ParsersCore

struct SearchTests {
    @Test(arguments: AppLanguage.allCases)
    func documentsFollowTheGuide(_ language: AppLanguage) throws {
        let dir = ResourceLocator.directory(for: language)
        let guide = try Guide.load(from: dir)
        let book = try ExerciseBook.load(from: dir)
        let documents = ParsersSearch.documents(language)

        for chapter in guide.chapters {
            let own = documents.filter { $0.target.route == "chapter:" + chapter.id }
            #expect(own.first?.title == chapter.title)
            #expect(own.first?.target.anchor == nil)
            let anchors = chapter.blocks.compactMap { block -> String? in
                if case .heading(_, _, let anchor) = block { anchor } else { nil }
            }
            // A heading with only entries under it doesn't become a snippet: the entries are what
            // shows up in search.
            let onlyTerms = zip(chapter.blocks, chapter.blocks.dropFirst()).count {
                if case (.heading, .glossary) = $0 { true } else { false }
            }
            // Each document anchor is a heading of the chapter, and every heading with text under
            // it has a document.
            #expect(Set(own.compactMap(\.target.anchor)).isSubset(of: anchors), "\(chapter.id)")
            #expect(own.filter { $0.kind == .section }.compactMap(\.target.anchor).count >= anchors.count - onlyTerms - 2, "\(chapter.id)")
        }
        #expect(documents.contains { $0.kind == .glossary })
        #expect(documents.filter { $0.target.route.hasPrefix("exercise:") }.map(\.target.route) == book.exercises.map { "exercise:" + $0.id })
        #expect(documents.filter { $0.target.route == "library" }.map(\.target.anchor) == LibraryPage.Section.allCases.map(\.rawValue))
        #expect(documents.allSatisfy { !$0.title.isEmpty })
    }

    @Test(arguments: AppLanguage.allCases)
    func leavesHintsAndSolutionsOut(_ language: AppLanguage) throws {
        let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
        let texts = ParsersSearch.documents(language).map(\.text).joined(separator: "\n")
        for exercise in book.exercises {
            for hint in exercise.hints.map(RichText.plain) where hint.count >= 40 {
                #expect(!texts.contains(hint), "\(exercise.id): \(hint)")
            }
            #expect(!texts.contains(exercise.solution.trimmingCharacters(in: .whitespacesAndNewlines)), "\(exercise.id)")
        }
    }
}
