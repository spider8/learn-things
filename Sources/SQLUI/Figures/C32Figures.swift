import LearnUI
import SwiftUI

/// Capítulo 32: o mundo analítico.
enum C32Figures: String, FigureGroup {
    case star = "star-walk"
    case versions = "scd-versions"
    case sketch = "distinct-sketch"
    case snapshots = "snapshot-pointer"

    var body: some View {
        switch self {
        case .star: StarFigure()
        case .versions: VersionsFigure()
        case .sketch: SketchFigure()
        case .snapshots: SnapshotFigure()
        }
    }
}
