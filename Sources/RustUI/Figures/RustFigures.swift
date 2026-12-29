import LearnUI

/// Os desenhos dos capítulos, um grupo por arquivo desta pasta. A cor do curso é quase a do erro, e a
/// linha da vez fica azul.
package enum RustFigures {
    package static let all = CourseFigures(course: .rust, line: TokenPalette.identifier, groups: [
        FirstStepsFigures.self, VariableFigures.self, TypeFigures.self, ControlFlowFigures.self, OwnershipFigures.self, BorrowFigures.self,
        SliceFigures.self, StructFigures.self, EnumFigures.self, CollectionFigures.self, ErrorFigures.self, ModuleFigures.self, GenericFigures.self, TraitsInPracticeFigures.self,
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
