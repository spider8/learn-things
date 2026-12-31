import Testing
import ParsersCore
import LearnCore

/// Welcome counts exercises with `items`, without loading the course: it has to give the same list.
@Test(arguments: AppLanguage.allCases)
func itemsMatchTheLoadedBook(_ language: AppLanguage) throws {
    let resources = ResourceLocator.directory(for: language)
    let book = try ExerciseBook.load(from: resources)
    #expect(try ExerciseBook.items(from: resources) == book.exercises.map { CourseItem(id: $0.id, title: $0.title) })
}
