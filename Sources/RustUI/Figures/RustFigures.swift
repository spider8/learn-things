import LearnUI

/// Os desenhos dos capítulos, um grupo por arquivo desta pasta.
package enum RustFigures {
    package static let all = CourseFigures(course: .rust, groups: [
        LifetimeFigures.self,
        ClosureFigures.self,
        PointerFigures.self,
        ConcurrencyFigures.self,
        FileFigures.self,
        TestingFigures.self,
        ReviewFigures.self,
        ProjectFigures.self,
        AsyncFigures.self,
        InteriorFigures.self,
        DispatchFigures.self,
        MacroFigures.self,
        UnsafeFigures.self,
    ])
}
