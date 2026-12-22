import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CameraFigures: String, FigureGroup {
    case pending = "projection-camera-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
