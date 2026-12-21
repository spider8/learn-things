import LearnCore

public extension Exercise {
    /// O autocomplete do exercício: a biblioteca do Scanner e o que só ele declara.
    func completer(_ sources: RuntimeSources, language: AppLanguage) -> TypeScriptCompleter {
        TypeScriptCompleter(language: language, libraries: [declarations, sources.declarations].compactMap { $0 }.map { .init($0, showsDocs: true) })
    }
}
