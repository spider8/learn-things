import Foundation
import Testing
import CodeCore
import LearnCore

/// Um curso de programação nos dois idiomas, e o que ele tem de seu nos testes de conteúdo.
/// Cada verificação de paridade, de sobras e de conteúdo existe uma vez neste alvo e roda em
/// Rust, Go e Shell; o que muda de um curso para outro é dado, declarado em `Rust.swift`,
/// `Go.swift` e `Shell.swift`.
struct CodeCourse: Sendable, CustomTestStringConvertible {
    let engine: any CodeLanguage
    let pt: Course
    let en: Course

    /// O título curto de `.fix`, em inglês e em português.
    let fixLabel: (en: String, pt: String)
    /// Os ids das explicações do glossário, na ordem.
    let glossary: @Sendable (AppLanguage) -> [String]
    /// O código de erro que um texto cita (`E0382`), quando o curso cita erros por código. Um
    /// código é o mesmo nos dois idiomas; uma mensagem citada (`erro:declared and not used: x`)
    /// cita nomes do código, que são traduzidos.
    let errorCode: (@Sendable (String) -> String?)?
    /// O título que um teste ganha quando não tem um próprio, a partir do nome da função. Nil
    /// quando um título escolhido pode ser igual a ele: no Go, `// Numbers` sobre `TestNumbers`.
    let untitled: (@Sendable (String) -> String)?
    /// O nome inglês do arquivo do aluno, sem a extensão, como padrão de `Regex`.
    let englishStem: String
    /// Sufixos que o nome do arquivo não pode ter (no Go, os de plataforma).
    let forbiddenStemSuffixes: [String]
    /// Exercícios cujo arquivo tem o mesmo nome nos dois idiomas, porque a palavra é a mesma.
    let sameFileName: Set<String>
    /// Como o código inicial de todo exercício começa; vazio quando não importa.
    let starterPrefixes: [String]
    /// Os capítulos têm diagramas de memória.
    let hasMemoryDiagrams: Bool
    /// Nomes próprios que contêm palavras de sobra (`Command Line Tools`), tirados do texto antes
    /// da procura.
    let properNames: [String]
    /// Texto que o aluno lê fora dos capítulos e exercícios (os experimentos do Rascunho do Rust).
    let extraProse: @Sendable (AppLanguage) -> [(String, String)]

    init(_ engine: some CodeLanguage, fixLabel: (en: String, pt: String), glossary: @escaping @Sendable (AppLanguage) -> [String],
         errorCode: (@Sendable (String) -> String?)? = nil, untitled: (@Sendable (String) -> String)? = nil,
         englishStem: String, forbiddenStemSuffixes: [String] = [], sameFileName: Set<String> = [],
         starterPrefixes: [String] = [], hasMemoryDiagrams: Bool = false, properNames: [String] = [],
         extraProse: @escaping @Sendable (AppLanguage) -> [(String, String)] = { _ in [] }) {
        self.engine = engine
        pt = try! engine.loadCourse(.pt)
        en = try! engine.loadCourse(.en)
        self.fixLabel = fixLabel
        self.glossary = glossary
        self.errorCode = errorCode
        self.untitled = untitled
        self.englishStem = englishStem
        self.forbiddenStemSuffixes = forbiddenStemSuffixes
        self.sameFileName = sameFileName
        self.starterPrefixes = starterPrefixes
        self.hasMemoryDiagrams = hasMemoryDiagrams
        self.properNames = properNames
        self.extraProse = extraProse
    }

    static let all: [CodeCourse] = [.rust, .go, .shell]

    var testDescription: String { engine.course.title(.en) }

    subscript(language: AppLanguage) -> Course { language == .pt ? pt : en }

    var exercises: [Exercise] { pt.exercises + en.exercises }
    /// Os exercícios com arquivo para escrever e testes para passar; os de previsão ficam de fora.
    var graded: [Exercise] { exercises.filter { $0.kind != .predict } }
    var predictions: [Exercise] { exercises.filter { $0.kind == .predict } }
}

extension Exercise {
    /// `en/forno`: o mesmo id existe nos dois idiomas.
    var tag: String { language.rawValue + "/" + id }
}

/// Os títulos `## ` de um capítulo, fora dos blocos de código.
func headings(_ text: String) -> [Substring] {
    var inCode = false
    return text.split(separator: "\n").filter { line in
        if line.hasPrefix("```") { inCode.toggle() }
        return !inCode && line.hasPrefix("## ")
    }
}

/// Comentários e textos entre aspas de um código.
func codeProse(_ code: String, in engine: any CodeLanguage) -> String {
    let ns = code as NSString
    return engine.highlight(code).filter { $0.kind == .comment || $0.kind == .string }
        .map { ns.substring(with: $0.range) }.joined(separator: "\n")
}
