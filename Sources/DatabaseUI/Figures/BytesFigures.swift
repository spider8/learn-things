import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum BytesFigures: String, FigureGroup {
    case pending = "database-bytes-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
