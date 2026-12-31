import LearnUI
import SwiftUI

/// Chapter 23: B+tree, LSM and columnar.
enum C23Figures: String, FigureGroup {
    case split = "btree-split"
    case searching = "split-while-searching"
    case life = "index-after-delete"
    case lsm = "lsm-walk"
    case compaction = "compaction-cost"
    case layout = "row-vs-column-pages"
    case placement = "heap-vs-clustered-lookup"
    case bloom = "bloom-bits"

    var body: some View {
        switch self {
        case .split: SplitFigure()
        case .searching: SplitWhileSearchingFigure()
        case .life: IndexLifeFigure()
        case .lsm: LsmFigure()
        case .compaction: CompactionFigure()
        case .layout: LayoutFigure()
        case .placement: RowPlacementFigure()
        case .bloom: BloomFigure()
        }
    }
}
