import LearnCore

public extension Exercise {
    /// The exercise's autocomplete: the Scanner library and what only it declares.
    func completer(_ sources: RuntimeSources, language: AppLanguage) -> TypeScriptCompleter {
        TypeScriptCompleter(language: language, libraries: [declarations, sources.declarations].compactMap { $0 }.map { .init($0, showsDocs: true) })
    }
}
