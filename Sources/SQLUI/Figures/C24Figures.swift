import LearnUI
import SwiftUI

/// Chapter 24: how the executor joins two tables.
enum C24Figures: String, FigureGroup {
    case firstRow = "first-row-cost"
    case batches = "hash-join-batches"
    case joinPages = "join-pages"
    case sortRuns = "sort-runs"

    var body: some View {
        switch self {
        case .firstRow: FirstRowFigure()
        case .batches: HashBatchesFigure()
        case .joinPages: JoinPagesFigure()
        case .sortRuns: SortRunsFigure()
        }
    }
}
