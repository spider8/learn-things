import LearnUI
import SwiftUI

/// Chapter 29: replication, backup and high availability.
enum C29Figures: String, FigureGroup {
    case tape = "wal-tape"
    case lease = "leader-lease"
    case read = "read-your-writes"
    case recovery = "pitr-timeline"

    var body: some View {
        switch self {
        case .tape: WalTapeFigure()
        case .lease: LeaseFigure()
        case .read: ReadYourWritesFigure()
        case .recovery: RecoveryFigure()
        }
    }
}
