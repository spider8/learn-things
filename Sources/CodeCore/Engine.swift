import Foundation
import LearnCore

/// Uma linguagem de um curso de programação: como os arquivos dela são guardados, como o código
/// é pintado e editado, como os exemplos dos capítulos se montam e como os erros são explicados.
/// O que precisa da ferramenta instalada (compilar, rodar, testar) vem do `CodeToolchain` que
/// `findToolchain` encontra.
public protocol CodeLanguage: Sendable {
    var format: CourseFormat { get }
    var editing: EditingStyle { get }
    /// As linguagens dos blocos de capítulo que são desta linguagem, e são pintados como ela:
    /// `rust`; `bash` e `sh`.
    var codeTags: Set<String> { get }
    /// O arquivo em que um exemplo de capítulo roda, e cujo nome aparece nas mensagens.
    func exampleFile(in language: AppLanguage) -> String
    func highlight(_ code: String) -> [HighlightSpan]
    /// Um bloco de código de capítulo: `info` é o que vem depois das crases.
    func example(info: String, body: String) -> CodeExample
    /// O nome de cada tipo de exercício, como aparece na barra lateral e no enunciado.
    func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String
    /// O título curto de uma mensagem: `erro[E0382]`, `go vet · main.go:4`, `ShellCheck`.
    func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String
    /// A explicação curta de uma mensagem do compilador, se ela é uma das conhecidas.
    func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry?
    /// A explicação curta de um pânico conhecido.
    func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry?
    /// As explicações das reclamações conhecidas numa saída de erro inteira.
    func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry]
    /// Um link para a explicação de um aviso na documentação da ferramenta (a wiki do ShellCheck).
    func documentation(for diagnostic: Diagnostic) -> URL?
    /// O arquivo em que ficam os testes de um exercício, como aparece nas mensagens de falha.
    func testFile(for exercise: Exercise) -> String?
    /// Procura a ferramenta instalada. Um app aberto pelo Finder não herda o PATH do terminal,
    /// então cada linguagem sabe onde procurar.
    func findToolchain() async -> ToolchainSearch
}

public extension CodeLanguage {
    var course: CourseID { format.course }

    func glossary(forPanic message: String, in language: AppLanguage) -> GlossaryEntry? { nil }
    func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry] { [] }
    func documentation(for diagnostic: Diagnostic) -> URL? { nil }
    func testFile(for exercise: Exercise) -> String? { nil }

    func loadCourse(_ language: AppLanguage, from resources: URL? = nil) throws -> Course {
        try Course.load(format, from: resources ?? format.resources, language: language)
    }

    /// Os blocos de código de um capítulo, na ordem.
    func examples(in markdown: String) -> [CodeExample] {
        Course.fencedBlocks(in: markdown).map { example(info: $0.info, body: $0.body) }
    }

    /// O código com comentários e textos entre aspas trocados por espaços, mantendo as quebras de
    /// linha no lugar: o que sobra é o que conta numa palavra proibida.
    func withoutCommentsAndStrings(_ code: String) -> String {
        var units = Array(code.utf16)
        for span in highlight(code) where span.kind == .comment || span.kind == .string {
            for i in span.range.location..<min(units.count, NSMaxRange(span.range)) where units[i] != 0x0A {
                units[i] = 0x20
            }
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// As palavras proibidas que o código usa, fora de comentários e textos.
    func violations(of exercise: Exercise, in code: String) -> [Exercise.Violation] {
        exercise.forbidden.isEmpty ? [] : exercise.violations(inCleaned: withoutCommentsAndStrings(code))
    }
}

/// Como o editor trata a linguagem.
public struct EditingStyle: Sendable {
    /// O que o Tab insere e o que um nível de recuo vale: quatro espaços (rustfmt), uma
    /// tabulação (gofmt), dois espaços (shell).
    public let indent: String
    /// O que ⌘/ põe no começo da linha: `//` ou `#`.
    public let lineComment: String
    /// Palavras no fim de uma linha que fazem a seguinte entrar um nível: `{`, `then`, `do`.
    public let openers: [String]
    /// Palavras que, sozinhas no começo da linha, voltam um nível: `fi`, `done`, `esac`.
    public let closers: Set<String>
    /// Entre um `{` e o `}` que já está logo depois, o Enter abre uma linha vazia no meio.
    public let splitsPairs: Bool

    public init(indent: String, lineComment: String, openers: [String], closers: Set<String> = [], splitsPairs: Bool) {
        self.indent = indent
        self.lineComment = lineComment
        self.openers = openers
        self.closers = closers
        self.splitsPairs = splitsPairs
    }
}

/// O resultado da procura pela ferramenta da linguagem.
public enum ToolchainSearch: Sendable {
    case found(any CodeToolchain)
    /// Não achou nenhuma, ou achou uma velha demais para o curso.
    case missing(outdated: (any CodeToolchain)?)
}

/// A ferramenta instalada (o `rustc`, o `go`, o `bash`), pronta para criar quem roda o código.
public protocol CodeToolchain: Sendable {
    /// A versão inteira, como a ferramenta diz: "rustc 1.100.1 (20ddd0171 2026-11-25)".
    var version: String { get }
    /// A linha curta no topo da barra lateral: "rustc 1.100.1 · edição 2024", "Go 1.25.4".
    func summary(in language: AppLanguage) -> String
    /// O nome e a versão curta, nas Boas-vindas: "rustc 1.100.1", "Go 1.25.4", "bash 3.2.57".
    var title: String { get }
    /// O caminho da ferramenta principal.
    var location: String { get }
    /// Uma linha sobre como o app a usa: "Edição 2024, em modo de depuração."
    func note(in language: AppLanguage) -> String
    func runner(language: AppLanguage) -> any CodeRunner
}

/// Um programa para rodar: o código, o nome do arquivo (que aparece nas mensagens) e o que mais
/// a linguagem aceitar.
public struct Program: Sendable {
    public let code: String
    public let fileName: String
    public let stdin: String?
    public let arguments: [String]
    /// Arquivos criados na pasta da rodada.
    public let files: [String: String]
    /// Passa também o verificador (o ShellCheck), cujas queixas voltam como avisos.
    public let lint: Bool

    public init(code: String, fileName: String, stdin: String? = nil, arguments: [String] = [], files: [String: String] = [:],
                lint: Bool = false) {
        self.code = code
        self.fileName = fileName
        self.stdin = stdin
        self.arguments = arguments
        self.files = files
        self.lint = lint
    }
}

/// Quem compila, roda e testa o código do aluno. Cada rodada usa uma pasta temporária própria,
/// apagada no fim.
public protocol CodeRunner: Sendable {
    /// Prazo de cada teste e de cada programa: um laço sem fim é interrompido aqui.
    var testTimeLimit: Duration { get }
    var runTimeLimit: Duration { get }
    /// Roda os testes do exercício com o código do aluno.
    func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome
    func run(_ program: Program) async -> RunOutcome
    /// Um exemplo de capítulo, com as mensagens vistas como estão no bloco.
    func run(example: CodeExample, course: Course) async -> RunOutcome
    /// O programa de um exercício de previsão, rodado de verdade depois da resposta.
    func reveal(_ exercise: Exercise, course: Course) async -> RunOutcome
    /// Cada prefixo de um pipeline: só a primeira etapa, as duas primeiras, e assim por diante.
    func stages(_ trace: PipelineTrace, course: Course) async -> [StageResult]
}

public extension CodeRunner {
    func stages(_ trace: PipelineTrace, course: Course) async -> [StageResult] { [] }
}
