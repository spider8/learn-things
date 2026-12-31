import DatabaseUI
import BrowserUI
import ProjectionUI
import EditorUI
import LearnCore
import LearnUI
import GoUI
import ParsersUI
import RustUI
import SQLUI
import ShellUI
import TCPUI

/// The course modules, in the order of the Welcome screen.
enum Courses {
    static let all: [CourseEntry] = [
        TCPCourse.entry,
        SQLCourse.entry,
        ParsersCourse.entry,
        RustCourse.entry,
        GoCourse.entry,
        ShellCourse.entry,
        DatabaseCourse.entry,
        EditorCourse.entry,
        BrowserCourse.entry,
        ProjectionCourse.entry,
    ]

    static var ids: [CourseID] { CourseID.allCases.filter { id in all.contains { $0.id == id } } }

    static func entry(_ course: CourseID) -> CourseEntry {
        all.first { $0.id == course }!
    }
}
