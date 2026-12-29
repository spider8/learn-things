import LearnUI
import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
enum TCPFigures {
    static let all = CourseFigures(course: .tcp, groups: [
        HTTPFigures.self,
        LayersFigures.self,
        AddressesFigures.self,
        LossFigures.self,
    ])
}
