import LearnUI
import PieceUI

/// The course's figures, one group per file in this folder.
enum BrowserFigures {
    static let all = CourseFigures(course: .browser, groups: [
        MarkupFigures.self,
        MachineFigures.self,
        StyleFigures.self,
        SheetFigures.self,
        ValueFigures.self,
        BoxTreeFigures.self,
        BoxFigures.self,
        MarginFigures.self,
        LineFigures.self,
        PaintFigures.self,
        ChangeFigures.self,
        AddressFigures.self,
        ProcessFigures.self,
    ])
}
