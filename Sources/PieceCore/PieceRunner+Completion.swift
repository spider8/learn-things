import LearnCore

public extension PieceRunner {
    /// Autocomplete for the learner's code: the types and pieces already in its context. The tests'
    /// case tables are left out, since they're large and declare nothing useful.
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

    /// Of the scripts' comments, only the `// en:` and `// pt:` ones are for the learner: the one
    /// in the requested language stays, without the tag. The others talk about how the course
    /// works.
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
