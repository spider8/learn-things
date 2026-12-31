import LearnUI
import SwiftUI

/// Chapter 33: the catalog.
enum C33Figures: String, FigureGroup {
    case rows = "create-table-rows"
    case tuple = "tuple-needs-catalog"
    case invalidation = "catalog-invalidation"

    var body: some View {
        switch self {
        case .rows: CatalogRowsFigure()
        case .tuple: TupleReadingFigure()
        case .invalidation: InvalidationFigure()
        }
    }
}
