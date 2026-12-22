import PieceUI

/// As figuras do curso, um grupo por arquivo desta pasta.
enum DatabaseFigures {
    static let all = PieceFigures(course: .database, groups: [
        BytesFigures.self,
        PagesFigures.self,
        PageCheckpointsFigures.self,
        TreeReadingsFigures.self,
        TreeCheckpointsFigures.self,
        QueryReadingsFigures.self,
        QueryCheckpointsFigures.self,
        CrashReadingsFigures.self,
        CrashCheckpointsFigures.self,
        CloserReadingsFigures.self,
        CloserCheckpointsFigures.self,
    ])
}
