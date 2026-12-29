import LearnUI

/// Os desenhos do guia, um grupo por arquivo desta pasta. Um bloco `drawing` cita o id de um caso, e
/// entra no guia pelo arquivo do capítulo em `tools/sql/chapters`.
enum SQLFigures {
    static let all = CourseFigures(course: .sql, groups: [ProtocolFigures.self])
}
