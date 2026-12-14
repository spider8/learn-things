import CodeCore
import LearnCore
import RustCore

extension CodeCourse {
    static let rust = CodeCourse(
        RustLanguage(),
        fixLabel: ("Make it compile", "Faça compilar"),
        glossary: { ErrorGlossary.all(in: $0).map(\.code) },
        errorCode: { $0.firstMatch(of: /E0\d{3}/).map { String($0.output) } },
        untitled: { $0.replacingOccurrences(of: "_", with: " ") },
        englishStem: "[a-z][a-z0-9_]*",
        sameFileName: ["collatz", "fibonacci", "volume"],
        hasMemoryDiagrams: true,
        extraProse: { language in
            try! PlaygroundExperiment.load(language).flatMap { exp in
                let code = exp.workspace.files.filter { $0.name.hasSuffix(".rs") }
                    .map { codeProse($0.content, in: RustLanguage()) }.joined(separator: "\n")
                return [("playground/\(exp.id)", exp.title + "\n" + exp.summary), ("playground/\(exp.id) (código)", code)]
            }
        }
    )
}
