import LearnUI
import SwiftUI

/// Capítulo 24: como o executor junta duas tabelas.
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
