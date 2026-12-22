import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum AddressesFigures: String, FigureGroup {
    case pending = "tcp-addresses-pending"

    var body: some View {
        switch self {
        case .pending: EmptyView()
        }
    }
}
