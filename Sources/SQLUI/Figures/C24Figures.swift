import LearnUI
import SwiftUI

/// Capítulo 24: como o executor junta duas tabelas.
enum C24Figures: String, FigureGroup {
    case firstRow = "first-row-cost"
    case batches = "hash-join-batches"
    case joins = "join-algorithms"

    var body: some View {
        switch self {
        case .firstRow: FirstRowFigure()
        case .batches: HashBatchesFigure()
        case .joins: JoinPathFigure()
        }
    }
}
