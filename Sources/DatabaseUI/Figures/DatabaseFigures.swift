import LearnUI
import PieceUI

/// The course's figures, one group per file in this folder.
enum DatabaseFigures {
    static let all = CourseFigures(course: .database, groups: [
        PromiseFigures.self,
        BytesFigures.self,
        PagesFigures.self,
        PageCostFigures.self,
        CacheFigures.self,
        PageCheckpointsFigures.self,
        TreeReadingsFigures.self,
        TreeGrowthFigures.self,
        IndexPathFigures.self,
        TreeCheckpointsFigures.self,
        QueryReadingsFigures.self,
        QueryCheckpointsFigures.self,
        CrashReadingsFigures.self,
        CrashCheckpointsFigures.self,
        AffinityFigures.self,
        CloserReadingsFigures.self,
        CloserCheckpointsFigures.self,
        JoinFigures.self,
        CostFigures.self,
        TransactionFigures.self,
        DurabilityFigures.self,
        SnapshotFigures.self,
        SharedIndexFigures.self,
        OverflowFigures.self,
    ])
}
