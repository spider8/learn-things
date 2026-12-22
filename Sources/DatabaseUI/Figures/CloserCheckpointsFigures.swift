import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CloserCheckpointsFigures: String, FigureGroup {
    case pending = "database-closercheckpoints-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
