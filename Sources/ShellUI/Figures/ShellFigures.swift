import LearnUI

/// Os desenhos dos capítulos, um grupo por arquivo desta pasta.
package enum ShellFigures {
    package static let all = CourseFigures(course: .shell, groups: [
        CommandFigures.self,
        VariableFigures.self,
        ArgumentFigures.self,
        ConditionFigures.self,
        LoopFigures.self,
        FunctionFigures.self,
        ExpansionFigures.self,
        StreamFigures.self,
        ProcessFigures.self,
        ArrayFigures.self,
        RobustFigures.self,
        GrepFigures.self,
        RegexFigures.self,
        CutFigures.self,
        SortFigures.self,
        TrFigures.self,
        SedFigures.self,
        AwkFigures.self,
        FindFigures.self,
    ])
}
