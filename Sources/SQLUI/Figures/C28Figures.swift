import LearnUI
import SwiftUI

/// Capítulo 28: mudar o esquema com a aplicação no ar.
enum C28Figures: String, FigureGroup {
    case expandContract = "expand-contract-walk"
    case window = "migration-timeline"
    case indexBuild = "cic-phases"
    case backfill = "backfill-batches"

    var body: some View {
        switch self {
        case .expandContract: ExpandContractFigure()
        case .window: WindowFigure()
        case .indexBuild: IndexBuildFigure()
        case .backfill: BackfillFigure()
        }
    }
}
