import LearnUI
import SwiftUI

/// Capítulo 31: dialetos.
enum C31Figures: String, FigureGroup {
    case engines = "one-insert-four-engines"
    case replace = "replace-deletes-children"
    case gaps = "gap-locks"
    case midnights = "midnights-crossed"

    var body: some View {
        switch self {
        case .engines: EnginesFigure()
        case .replace: ReplaceFigure()
        case .gaps: GapFigure()
        case .midnights: MidnightsFigure()
        }
    }
}
