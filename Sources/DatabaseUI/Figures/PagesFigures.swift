import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PagesFigures: String, FigureGroup {
    case pending = "database-pages-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
