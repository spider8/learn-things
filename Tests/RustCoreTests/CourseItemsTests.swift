import Testing
import CodeCore
import LearnCore
import RustCore

/// The Welcome screen counts exercises from the index and reads only the title of the next one: it
/// must give the same as the loaded course.
@Test(arguments: AppLanguage.allCases)
func exerciseIDsAndTitlesMatchTheLoadedCourse(_ language: AppLanguage) throws {
    let format = RustLanguage().format
    let course = try Course.load(format, from: format.resources, language: language)
    #expect(try Course.exerciseIDs(from: format.resources, language: language) == course.exercises.map(\.id))
    for exercise in course.exercises {
        #expect(try Course.exerciseTitle(exercise.id, from: format.resources, language: language) == exercise.title)
    }
}
