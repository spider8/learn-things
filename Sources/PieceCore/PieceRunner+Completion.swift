import LearnCore

public extension PieceRunner {
    /// O autocomplete do código do aluno: os tipos e as peças que já estão no contexto dele. As
    /// tabelas de casos dos testes ficam de fora, que são grandes e não declaram nada de útil.
    func completer(_ language: AppLanguage) -> TypeScriptCompleter {
        completers.withLock { made in
            if let completer = made[language] { return completer }
            let libraries = references.filter { !$0.name.hasSuffix("cases") && $0.name != "html5lib" }
                .map { TypeScriptCompleter.Library(Self.documented($0.source, language), showsDocs: true) }
            let completer = TypeScriptCompleter(language: language, libraries: libraries)
            made[language] = completer
            return completer
        }
    }

    /// Dos comentários dos scripts, só os `// en:` e `// pt:` são para o aluno: fica o do idioma
    /// pedido, sem a etiqueta. Os outros estão só em português e falam do funcionamento do curso.
    internal static func documented(_ source: String, _ language: AppLanguage) -> String {
        let tagged = /^\s*\/\/ (en|pt): (.*)$/
        return source.replacing(/(?m)^[ \t]*\/\*[\s\S]*?\*\//, with: "")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .compactMap { line -> String? in
                if let match = line.wholeMatch(of: tagged) {
                    return match.output.1 == language.rawValue ? "// \(match.output.2)" : nil
                }
                return line.trimmingPrefix(while: \.isWhitespace).hasPrefix("//") ? "" : String(line)
            }
            .joined(separator: "\n")
    }
}
