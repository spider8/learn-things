import LearnUI
import SwiftUI

/// Capítulo 21, além do protocolo (`ProtocolFigures`): as etapas de uma consulta e o que a sessão segura.
enum C21Figures: String, FigureGroup {
    case pipeline = "query-pipeline"
    case guess = "where-it-stops"
    case pull = "pull-one-row"
    case joinOrder = "join-order-search"
    case joinSize = "join-search-size"
    case session = "session-state"

    var body: some View {
        switch self {
        case .pipeline: PipelineFigure()
        case .guess: StageGuessFigure()
        case .pull: PullFigure()
        case .joinOrder: JoinOrderFigure()
        case .joinSize: JoinSizeFigure()
        case .session: IdleSessionFigure()
        }
    }
}
