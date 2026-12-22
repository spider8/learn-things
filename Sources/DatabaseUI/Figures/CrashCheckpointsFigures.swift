import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CrashCheckpointsFigures: String, FigureGroup {
    case pending = "database-crashcheckpoints-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
