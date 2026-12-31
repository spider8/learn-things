import LearnUI
import SwiftUI

/// Chapter 25: functions and triggers.
enum C25Figures: String, FigureGroup {
    case triggers = "trigger-timeline"
    case volatility = "volatility-calls"

    var body: some View {
        switch self {
        case .triggers: TriggerFigure()
        case .volatility: VolatilityFigure()
        }
    }
}
