import LearnUI
import SwiftUI

/// Chapter 22: pages, tuples, buffer pool and WAL.
enum C22Figures: String, FigureGroup {
    case header = "heap-page-header"
    case tuple = "tuple-layout"
    case toast = "toast-path"
    case freeSpace = "free-space-tree"
    case clock = "clock-sweep"
    case crash = "wal-crash-recovery"
    case images = "full-page-writes"

    var body: some View {
        switch self {
        case .header: HeapHeaderFigure()
        case .tuple: TupleLayoutFigure()
        case .toast: ToastPathFigure()
        case .freeSpace: FreeSpaceTreeFigure()
        case .clock: ClockSweepFigure()
        case .crash: CrashRecoveryFigure()
        case .images: PageImagesFigure()
        }
    }
}
