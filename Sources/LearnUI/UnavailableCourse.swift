import LearnCore
import Observation
import os
import SwiftUI

/// A course that didn't open because its content in the app is missing or unreadable. The window
/// shows the error and the rest of the app carries on: before, the whole app crashed, and crashed
/// again on every launch, because it reopens in the last course.
@MainActor
@Observable
public final class UnavailableCourseHost: CourseHost {
    public let course: CourseID
    private(set) var language: AppLanguage
    let error: String

    /// The course `make` opens, or this notice in its place if `make` fails.
    public static func open(_ course: CourseID, language: AppLanguage, _ make: () throws -> CourseHost) -> CourseHost {
        do {
            return try make()
        } catch {
            Logger(subsystem: "local.learn.learn-things", category: "courses")
                .error("\(course.rawValue, privacy: .public) did not open: \(String(describing: error), privacy: .public)")
            return UnavailableCourseHost(course: course, language: language, error: error)
        }
    }

    init(course: CourseID, language: AppLanguage, error: any Error) {
        self.course = course
        self.language = language
        self.error = String(describing: error)
    }

    public func view(of part: CoursePart) -> AnyView {
        switch part {
        case .sidebar: AnyView(CourseSwitcher(course).frame(maxHeight: .infinity, alignment: .top))
        case .screen: AnyView(UnavailableCourseView(host: self))
        case .inspector, .path: AnyView(EmptyView())
        }
    }
    public func setLanguage(_ language: AppLanguage) { self.language = language }
    public func requestReset() {}
    public func helpItems() -> [HelpItem] { [] }
    public func saveProgress() {}
    public func reveal(item: String) {}
    public func review(item: String, run: ReviewRun) {}
    public func open(route: String, anchor: String?) {}
    public var location: String? { nil }
    public var path: [CourseStep] { [] }
    public func open(step key: String) {}
    public var scalesText: Bool { false }
    public var screenMenu: MenuContent? { nil }
}

/// A course's content that didn't load, and where it came from.
public struct CourseResourceError: Error, CustomStringConvertible {
    public let location: URL
    public let underlying: any Error

    public init(_ location: URL, _ underlying: any Error) {
        self.location = location
        self.underlying = underlying
    }

    public var description: String { "\(location.path): \(underlying)" }
}

private struct UnavailableCourseView: View {
    let host: UnavailableCourseHost
    @Environment(\.library) private var library

    var body: some View {
        let lang = host.language
        let title = host.course.title(lang)
        ContentUnavailableView {
            Label(lang.t("\(title) Couldn’t Open", "O curso de \(title) não abriu"), systemImage: "exclamationmark.triangle")
        } description: {
            Text(lang.t(
                "Its content in the app is missing or damaged. The other courses work; reinstalling Learn Things brings this one back.",
                "O conteúdo dele no app falta ou está danificado. Os outros cursos funcionam; instalar o Learn Things de novo traz este de volta."
            ))
            Text(host.error)
                .font(.callout.monospaced())
                .textSelection(.enabled)
        } actions: {
            Button(lang.t("All Courses", "Todos os cursos")) { library.open(nil) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
