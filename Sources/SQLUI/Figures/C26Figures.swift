import LearnUI
import SwiftUI

/// Chapter 26: views and materialized views.
enum C26Figures: String, FigureGroup {
    case pushdown = "view-pushdown"
    case leak = "barrier-leak"
    case refresh = "refresh-modes"
    case ladder = "check-option-ladder"

    var body: some View {
        switch self {
        case .pushdown: PushdownFigure()
        case .leak: LeakFigure()
        case .refresh: RefreshFigure()
        case .ladder: CheckLadderFigure()
        }
    }
}
