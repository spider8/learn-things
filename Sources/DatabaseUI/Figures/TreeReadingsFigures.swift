import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TreeReadingsFigures: String, FigureGroup {
    case pending = "database-treereadings-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
