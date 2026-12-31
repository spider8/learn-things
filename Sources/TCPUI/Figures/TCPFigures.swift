import LearnUI
import PieceUI

/// The course's figures, one group per file in this folder.
enum TCPFigures {
    static let all = CourseFigures(course: .tcp, groups: [
        BitsFigures.self,
        DriverFigures.self,
        WireFigures.self,
        HTTPFigures.self,
        HTTPMessageFigures.self,
        HTTPResponseFigures.self,
        HTTPCacheFigures.self,
        HTTPBytesFigures.self,
        HTTPNewerFigures.self,
        HTTPTLSFigures.self,
        HTTPCheckpointFigures.self,
        LayersFigures.self,
        HeaderFigures.self,
        AddressesFigures.self,
        ConnectionFigures.self,
        StateFigures.self,
        WindowFigures.self,
        LossFigures.self,
        CongestionFigures.self,
        RealFigures.self,
        InternetFigures.self,
        CheckpointFigures.self,
    ])
}
