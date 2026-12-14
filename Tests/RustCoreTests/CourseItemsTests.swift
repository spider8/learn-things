import Testing
import CodeCore
import LearnCore
import RustCore

/// As Boas-vindas contam os exercícios pelo índice e leem só o título do próximo: tem de dar o
/// mesmo que o curso carregado.
@Test(arguments: AppLanguage.allCases)
func exerciseIDsAndTitlesMatchTheLoadedCourse(_ language: AppLanguage) throws {
    let format = RustLanguage().format
    let course = try Course.load(format, from: format.resources, language: language)
    #expect(try Course.exerciseIDs(from: format.resources, language: language) == course.exercises.map(\.id))
    for exercise in course.exercises {
        #expect(try Course.exerciseTitle(exercise.id, from: format.resources, language: language) == exercise.title)
    }
}
