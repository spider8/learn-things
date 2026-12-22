import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum QueryCheckpointsFigures: String, FigureGroup {
    case pending = "database-querycheckpoints-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
