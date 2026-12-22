import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum MarkupFigures: String, FigureGroup {
    case pending = "browser-markup-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
