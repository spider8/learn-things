import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PageCheckpointsFigures: String, FigureGroup {
    case pending = "database-pagecheckpoints-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
