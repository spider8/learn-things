import LearnUI
import SwiftUI

/// Capítulo 30: SQL na aplicação.
enum C30Figures: String, FigureGroup {
    case pool = "pool-transaction-mode"
    case retry = "idempotent-retry"
    case outbox = "outbox-crash"
    case load = "pool-queue"

    var body: some View {
        switch self {
        case .pool: PoolFigure()
        case .retry: RetryFigure()
        case .outbox: OutboxFigure()
        case .load: PoolLoadFigure()
        }
    }
}
