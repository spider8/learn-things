import LearnUI
import SwiftUI

/// Capítulo 31: dialetos.
enum C31Figures: String, FigureGroup {
    case engines = "one-insert-four-engines"
    case replace = "replace-deletes-children"

    var body: some View {
        switch self {
        case .engines: EnginesFigure()
        case .replace: ReplaceFigure()
        }
    }
}
