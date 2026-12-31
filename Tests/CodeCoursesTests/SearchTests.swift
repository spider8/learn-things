import Foundation
import Testing
import CodeCore
import LearnCore

/// What global search looks through in each programming course.
@Suite struct Search {
    /// Each chapter yields a document with its title and one per `## ` section, with the anchor
    /// that `-anchor` accepts; each exercise yields one, in course order.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func documentsFollowTheCourse(_ course: CodeCourse, _ language: AppLanguage) throws {
        let documents = try Course.searchDocuments(from: course.engine.format.resources, language: language)
        let content = course[language]
        for chapter in content.chapters {
            let own = documents.filter { $0.target.route == "chapter:" + chapter.id }
            #expect(own.first?.title == chapter.title)
            #expect(own.first?.target.anchor == nil)
            let anchors = own.dropFirst().map(\.target.anchor)
            #expect(anchors == headings(chapter.text).map { String($0.dropFirst(3)).trimmingCharacters(in: .whitespaces) }, "\(chapter.id)")
        }
        let exercises = documents.filter { $0.target.route.hasPrefix("exercise:") }
        #expect(exercises.map(\.target.route) == content.exercises.map { "exercise:" + $0.id })
        for (document, exercise) in zip(exercises, content.exercises) {
            #expect(document.kind == (exercise.kind == .predict ? .question : .exercise))
            #expect(document.title == exercise.title)
            #expect(!document.text.isEmpty, "\(exercise.tag)")
        }
        #expect(documents.allSatisfy { !$0.title.isEmpty && !$0.title.contains("`") && !$0.title.contains("**") })
    }

    /// Search can't become a shortcut to the answer.
    @Test(arguments: CodeCourse.all, AppLanguage.allCases)
    func leavesHintsAndSolutionsOut(_ course: CodeCourse, _ language: AppLanguage) throws {
        let documents = try Course.searchDocuments(from: course.engine.format.resources, language: language)
        let texts = documents.map(\.text).joined(separator: "\n")
        for exercise in course[language].exercises {
            for hint in exercise.hints.map(SearchText.plain) where hint.count >= 30 {
                #expect(!texts.contains(hint), "\(exercise.tag): \(hint)")
            }
            let solution = exercise.solution.trimmingCharacters(in: .whitespacesAndNewlines)
            if !solution.isEmpty {
                #expect(!texts.contains(solution), "\(exercise.tag)")
            }
        }
    }
}
