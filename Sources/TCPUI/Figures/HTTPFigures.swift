import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum HTTPFigures: String, FigureGroup {
    case pending = "tcp-http-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
