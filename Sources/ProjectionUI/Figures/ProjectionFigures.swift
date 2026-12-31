import LearnUI
import PieceUI

/// The course's figures, one group per file in this folder.
enum ProjectionFigures {
    static let all = CourseFigures(course: .projection, groups: [
        PlaneFigures.self, TiltFigures.self, VolumeFigures.self, CameraFigures.self, ViewFigures.self, GlobeFigures.self,
        ClockFigures.self, IsoFigures.self, BoxFigures.self, FacingFigures.self, ConvexFigures.self, PaintFigures.self, TurnFigures.self, DepthFigures.self,
        LightFigures.self, OrbitFigures.self, PerspectiveFigures.self, ClipFigures.self, HomogeneousFigures.self,
    ])
}
