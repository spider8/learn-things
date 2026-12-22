import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TreeCheckpointsFigures: String, FigureGroup {
    case pending = "database-treecheckpoints-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
