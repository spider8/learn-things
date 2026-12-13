import LearnCore
import LearnUI
import RustUI

/// Os módulos dos cursos, na ordem das Boas-vindas.
enum Courses {
    static let all: [CourseEntry] = [
        RustCourse.entry,
    ]

    static var ids: [CourseID] { CourseID.allCases.filter { id in all.contains { $0.id == id } } }

    static func entry(_ course: CourseID) -> CourseEntry {
        all.first { $0.id == course }!
    }
}
