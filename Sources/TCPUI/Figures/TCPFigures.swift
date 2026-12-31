import LearnUI
import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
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
