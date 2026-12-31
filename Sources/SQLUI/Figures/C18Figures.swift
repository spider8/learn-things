import LearnUI
import SwiftUI

/// Chapter 18: transactions and isolation.
enum C18Figures: String, FigureGroup {
    case savepoints = "savepoint-stack"
    case unique = "when-unique-checks"
    case commit = "commit-durability"
    case anomalies = "anomaly-by-level"
    case dependencies = "rw-dependencies"
    case recheck = "epq-recheck"

    var body: some View {
        switch self {
        case .savepoints: SavepointStackFigure()
        case .unique: UniqueCheckFigure()
        case .commit: CommitDurabilityFigure()
        case .anomalies: AnomalyByLevelFigure()
        case .dependencies: RwDependenciesFigure()
        case .recheck: RecheckFigure()
        }
    }
}
