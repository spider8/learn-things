import LearnCore
import Observation
import os
import SwiftUI

/// Um curso que não abriu porque o conteúdo dele no app falta ou não lê. A janela mostra o
/// erro e o resto do app segue: antes, o app inteiro caía, e caía de novo a cada abertura,
/// porque reabre no último curso.
@MainActor
@Observable
public final class UnavailableCourseHost: CourseHost {
    public let course: CourseID
    private(set) var language: AppLanguage
    let error: String

    /// O curso que `make` abre, ou este aviso no lugar dele se `make` falhar.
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

/// O conteúdo de um curso que não carregou, e de onde ele vinha.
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
