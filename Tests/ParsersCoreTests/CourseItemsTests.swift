import Testing
import ParsersCore
import LearnCore

/// As Boas-vindas contam os exercícios com `items`, sem carregar o curso: tem de dar a mesma lista.
@Test(arguments: AppLanguage.allCases)
func itemsMatchTheLoadedBook(_ language: AppLanguage) throws {
    let resources = ResourceLocator.directory(for: language)
    let book = try ExerciseBook.load(from: resources)
    #expect(try ExerciseBook.items(from: resources) == book.exercises.map { CourseItem(id: $0.id, title: $0.title) })
}
