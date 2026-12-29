import LearnUI
import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
enum ProjectionFigures {
    static let all = CourseFigures(course: .projection, groups: [
        PlaneFigures.self, TiltFigures.self, VolumeFigures.self, CameraFigures.self, ViewFigures.self, GlobeFigures.self,
    ])
}
