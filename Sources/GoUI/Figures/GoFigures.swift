import LearnUI

/// The chapters' drawings, one group per file in this folder.
package enum GoFigures {
    package static let all = CourseFigures(course: .go, groups: [
        BuildFigures.self,
        NumberFigures.self,
        TextFigures.self,
        BranchFigures.self,
        FunctionFigures.self,
        LoopFigures.self,
        StructFigures.self,
        InterfaceFigures.self,
        ErrorFigures.self,
        SliceFigures.self,
        ReadingFigures.self,
        ChannelFigures.self,
        GoroutineFigures.self,
        MutexFigures.self,
        ConcurrencyFigures.self,
        MapFigures.self,
        PointerFigures.self,
        GenericFigures.self,
        IteratorFigures.self,
        RuntimeFigures.self,
        PackageFigures.self,
        EnumFigures.self,
    ])
}
