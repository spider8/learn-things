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
/// resolveu e o primeiro ainda por resolver. As Boas-vindas contam os cursos de uma vez,
/// fora da thread principal, então nada aqui carrega mais que os ids.
public struct ProgressTally: Sendable, Equatable {
    public let done: Int
    public let total: Int
    /// O id do primeiro item não resolvido, na ordem do curso.
    public let next: String?
    /// Se o aluno já fez algo no curso, mesmo sem resolver nada: tentou um item ou saiu dele numa
    /// tela que não é a Visão geral (um capítulo lido, um exercício aberto).
    public let started: Bool

    /// A chave da Visão geral nas rotas de todos os cursos, a que o progresso grava.
    private static let overviewRoute = "welcome"

    public init(items: [String], solved: Set<String>, touched: Bool = false) {
        total = items.count
        done = items.count { solved.contains($0) }
        next = items.first { !solved.contains($0) }
        started = done > 0 || touched
    }

    /// Lê o progresso de um curso, no arquivo dado e no do outro idioma, porque o que foi resolvido
    /// vale nos dois (`SharedProgress`): os ids marcados `"solved": true` dentro de `key`
    /// (`exercises`, ou `checkpoints` no TCP), se há alguma entrada ali e a `lastRoute`, a tela
    /// em que o curso reabre. Um arquivo que falta ou não decodifica conta como nenhum progresso
    /// e fica onde está: quem o põe de lado é o `ProgressFile`, quando o curso abre.
    public init(items: [String], progressFile url: URL, under key: String) {
        var solved: Set<String> = []
        var touched = false
        for file in [url, ProgressFile<JSONValue>.twin(of: url)].compactMap(\.self) {
            let root = (try? Data(contentsOf: file))
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let entries = root[key] as? [String: Any] ?? [:]
            solved.formUnion(entries.compactMap { id, entry in
                (entry as? [String: Any])?["solved"] as? Bool == true ? id : nil
            })
            let lastRoute = root["lastRoute"] as? String
            touched = touched || !entries.isEmpty || lastRoute.map { $0 != Self.overviewRoute } ?? false
        }
        self.init(items: items, solved: solved, touched: touched)
    }
}
