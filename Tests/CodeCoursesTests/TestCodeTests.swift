import CodeCore
import LearnCore
import Testing

/// A failing test shows its own code: the whole function has to be found in the file.
@Test(arguments: CodeCourse.all)
func everyTestCanShowItsCode(_ course: CodeCourse) {
    for exercise in course.graded where course.engine.format.testsAreCode {
        for test in exercise.tests {
            let code = exercise.testCode(of: test)
            let text = code?.lines.joined(separator: "\n") ?? ""
            #expect(code != nil && text.count(where: { $0 == "{" }) == text.count(where: { $0 == "}" }), "\(exercise.tag): \(test.function ?? "")")
        }
    }
}
