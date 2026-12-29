import LearnUI
import SwiftUI

/// Capítulo 28: mudar o esquema com a aplicação no ar.
enum C28Figures: String, FigureGroup {
    case expandContract = "expand-contract-walk"
    case window = "migration-timeline"

    var body: some View {
        switch self {
        case .expandContract: ExpandContractFigure()
        case .window: WindowFigure()
        }
    }
}
