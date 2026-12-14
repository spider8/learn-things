import Foundation

/// Um item como o progresso de antes do diário o deixou: resolvido ou não, com quanta ajuda, e
/// se o aluno errou a resposta. Sem datas, que o progresso nunca guardou.
public struct StudySeed: Sendable, Equatable {
    public let id: String
    public var solved: Bool
    public var help: StudyHelp
    public var missed: Int

    public init(id: String, solved: Bool, help: StudyHelp = .none, missed: Int = 0) {
        self.id = id
        self.solved = solved
        self.help = help
        self.missed = missed
    }

    /// Os itens de um curso nos dois arquivos de progresso (`progresso.json` e
    /// `progress-en.json`), dentro de `key` (`exercises`, ou `checkpoints` no TCP).
    ///
    /// `sawSolution` só quer dizer ajuda onde `solutionIsHelp` diz que sim: na maioria dos cursos
    /// ele também era marcado quando o aluno abria a solução depois de acertar, para comparar.
    /// Ali ele conta como dicas, para não encher os pontos fracos de itens que não são.
    public static func read(_ course: CourseID, under key: String, solutionIsHelp: (String) -> Bool = { _ in false }) -> [StudySeed] {
        let files = AppLanguage.allCases.map { ProgressFile<JSONValue>.url(for: course, language: $0) }
        return read(files: files, under: key, solutionIsHelp: solutionIsHelp)
    }

    /// Os mesmos itens em arquivos dados: o SQL tem um arquivo só para os dois idiomas.
    public static func read(files: [URL], under key: String, solutionIsHelp: (String) -> Bool = { _ in false }) -> [StudySeed] {
        merging(files.map { file in
            let root = (try? Data(contentsOf: file))
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let entries = root[key] as? [String: Any] ?? [:]
            return entries.compactMap { id, value in
                guard let entry = value as? [String: Any] else { return nil }
                let solved = entry["solved"] as? Bool ?? false
                let hints = entry["hintsShown"] as? Int ?? 0
                let sawSolution = entry["sawSolution"] as? Bool ?? false
                // Uma previsão respondida e não resolvida foi respondida errado.
                let missed = entry["prediction"] is String && !solved ? 1 : 0
                let help: StudyHelp = sawSolution ? (solutionIsHelp(id) ? .solution : .hints) : hints > 0 ? .hints : .none
                guard solved || missed > 0 else { return nil }
                return StudySeed(id: id, solved: solved, help: help, missed: missed)
            }
        })
    }

    /// Junta listas do mesmo curso (os dois idiomas, ou exercícios e perguntas): um item resolvido
    /// em qualquer uma está resolvido, e vale a maior ajuda e o maior número de erros.
    public static func merging(_ lists: [[StudySeed]]) -> [StudySeed] {
        var byID: [String: StudySeed] = [:]
        var order: [String] = []
        for seed in lists.joined() {
            if var known = byID[seed.id] {
                known.solved = known.solved || seed.solved
                known.help = max(known.help, seed.help)
                known.missed = max(known.missed, seed.missed)
                byID[seed.id] = known
            } else {
                byID[seed.id] = seed
                order.append(seed.id)
            }
        }
        return order.map { byID[$0]! }
    }
}
