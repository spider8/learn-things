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
        C18Figures.self,
        C19SnapshotFigures.self,
        C19PageFigures.self,
        C20Figures.self,
        C21Figures.self,
        C22Figures.self,
        ProtocolFigures.self,
    ])
}
