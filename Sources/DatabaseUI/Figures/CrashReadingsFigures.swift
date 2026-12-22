import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CrashReadingsFigures: String, FigureGroup {
    case pending = "database-crashreadings-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
