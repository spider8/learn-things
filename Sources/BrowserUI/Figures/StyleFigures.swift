import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum StyleFigures: String, FigureGroup {
    case pending = "browser-style-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
