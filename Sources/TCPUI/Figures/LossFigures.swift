import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum LossFigures: String, FigureGroup {
    case pending = "tcp-loss-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
