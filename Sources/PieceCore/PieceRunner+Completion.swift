import LearnCore

public extension PieceRunner {
    /// O autocomplete do código do aluno: os tipos e as peças que já estão no contexto dele. As
    /// tabelas de casos dos testes ficam de fora, que são grandes e não declaram nada de útil.
    func completer(_ language: AppLanguage) -> TypeScriptCompleter {
        completers.withLock { made in
            if let completer = made[language] { return completer }
            let libraries = references.filter { !$0.name.hasSuffix("cases") && $0.name != "html5lib" }
                .map { TypeScriptCompleter.Library($0.source) }
            let completer = TypeScriptCompleter(language: language, libraries: libraries)
            made[language] = completer
            return completer
        }
    }
}
