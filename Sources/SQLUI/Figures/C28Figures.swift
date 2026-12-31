import LearnUI
import SwiftUI

/// Chapter 28: changing the schema with the application live.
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
