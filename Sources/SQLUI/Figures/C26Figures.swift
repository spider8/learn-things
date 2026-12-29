import LearnUI
import SwiftUI

/// Capítulo 26: views e materialized views.
enum C26Figures: String, FigureGroup {
    case pushdown = "view-pushdown"
    case leak = "barrier-leak"

    var body: some View {
        switch self {
        case .pushdown: PushdownFigure()
        case .leak: LeakFigure()
        }
    }
}
