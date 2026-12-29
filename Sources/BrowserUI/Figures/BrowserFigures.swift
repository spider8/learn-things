import LearnUI
import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
enum BrowserFigures {
    static let all = CourseFigures(course: .browser, groups: [
        MarkupFigures.self,
        StyleFigures.self,
    ])
}
