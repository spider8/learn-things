import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
enum ProjectionFigures {
    static let all = PieceFigures(course: .projection, groups: [
        PlaneFigures.self, TiltFigures.self, VolumeFigures.self, CameraFigures.self, ViewFigures.self, GlobeFigures.self,
    ])
}
