import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum QueryReadingsFigures: String, FigureGroup {
    case pending = "database-queryreadings-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
