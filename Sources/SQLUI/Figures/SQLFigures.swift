import LearnUI

/// Os desenhos do guia, um grupo por arquivo desta pasta. Um bloco `drawing` cita o id de um caso, e
/// entra no guia pelo arquivo do capítulo em `tools/sql/chapters`.
enum SQLFigures {
    static let all = CourseFigures(course: .sql, groups: [
        C01ModelFigures.self,
        C02DefinitionFigures.self,
        C03WriteFigures.self,
        C04OrderFigures.self,
        C05JoinFigures.self,
        C06AggregateFigures.self,
        C07SubqueryFigures.self,
        C08WindowFigures.self,
        C09SetFigures.self,
        C10DocumentFigures.self,
        C11NormalFigures.self,
        C12KeyFigures.self,
        C12TreeFigures.self,
        C12TimeFigures.self,
        C13QueryFigures.self,
        C13TrapFigures.self,
        C14TreeFigures.self,
        C14OrderFigures.self,
        C14CostFigures.self,
        C14BitmapFigures.self,
        C15PlanFigures.self,
        C15StatisticsFigures.self,
        C16WorkFigures.self,
        C16PagingFigures.self,
        C17PartitionFigures.self,
        C17ShardFigures.self,
        C18Figures.self,
        C19SnapshotFigures.self,
        C19PageFigures.self,
        C20Figures.self,
        C21Figures.self,
        C22Figures.self,
        ProtocolFigures.self,
    ])
}
