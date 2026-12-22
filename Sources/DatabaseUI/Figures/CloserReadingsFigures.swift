import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CloserReadingsFigures: String, FigureGroup {
    case pending = "database-closerreadings-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
