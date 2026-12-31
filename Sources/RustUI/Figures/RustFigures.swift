import LearnUI

/// The drawings of the chapters, one group per file in this folder. The course color is almost the
/// error color, and the current line is blue.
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
