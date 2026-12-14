import Foundation

/// Um exercício ou um checkpoint como as Boas-vindas do app o mostram: o id e o título.
public struct CourseItem: Decodable, Sendable, Equatable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// O progresso de um curso contado sem abrir o curso: quantos itens ele tem, quantos o aluno
/// resolveu e o primeiro ainda por resolver. As Boas-vindas contam os seis cursos de uma vez,
/// fora da thread principal, então nada aqui carrega mais que os ids.
public struct ProgressTally: Sendable, Equatable {
    public let done: Int
    public let total: Int
    /// O id do primeiro item não resolvido, na ordem do curso.
    public let next: String?

    public init(items: [String], solved: Set<String>) {
        total = items.count
        done = items.count { solved.contains($0) }
        next = items.first { !solved.contains($0) }
    }

    /// Os ids marcados `"solved": true` no arquivo de progresso de um curso, dentro de `key`
    /// (`exercises`, ou `checkpoints` no TCP). Um arquivo que falta ou não decodifica conta como
    /// nenhum progresso e fica onde está: quem o põe de lado é o `ProgressFile`, quando o curso
    /// abre.
    public static func solved(in url: URL, under key: String) -> Set<String> {
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = root[key] as? [String: Any] else { return [] }
        return Set(entries.compactMap { id, entry in
            (entry as? [String: Any])?["solved"] as? Bool == true ? id : nil
        })
    }
}
