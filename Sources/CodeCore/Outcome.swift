import Foundation
import LearnCore

/// Um programa (do Rascunho, de um exemplo de capítulo ou de uma previsão) depois de rodar.
public struct RunOutcome: Sendable {
    /// Os erros de compilação ou de sintaxe (e aí `process` é nil), ou os avisos e as
    /// reclamações de um programa que rodou.
    public let diagnostics: [Diagnostic]
    /// Nil quando não compilou, ou quando a sintaxe foi recusada.
    public let process: ProcessResult?
    /// Quanto o compilador levou; nil numa linguagem que não compila (o shell).
    public let compileTime: Duration?
    /// O pânico que derrubou o programa, se foi isso.
    public let panic: Panic?
    /// O que o app leu num relatório da saída de erro que sozinho não se explica: a corrida de dados do Go.
    public let finding: Finding?

    public init(diagnostics: [Diagnostic], process: ProcessResult?, compileTime: Duration? = nil, panic: Panic? = nil,
                finding: Finding? = nil) {
        self.diagnostics = diagnostics
        self.process = process
        self.compileTime = compileTime
        self.panic = panic
        self.finding = finding
    }

    public struct Finding: Sendable, Hashable {
        public let message: String
        public let location: SourceLocation?

        public init(message: String, location: SourceLocation?) {
            self.message = message
            self.location = location
        }
    }

    public struct Panic: Sendable, Hashable {
        public let message: String
        public let location: SourceLocation?
        /// `fatal error:` do Go em vez de `panic:`: um deadlock, que nem `recover` pega.
        public let fatal: Bool

        public init(message: String, location: SourceLocation?, fatal: Bool = false) {
            self.message = message
            self.location = location
            self.fatal = fatal
        }
    }

    /// Compilou (ou passou pela leitura da sintaxe) e rodou.
    public var ran: Bool { process != nil }
    public var errors: [Diagnostic] { diagnostics.filter { $0.level == .error } }
    public var warnings: [Diagnostic] { diagnostics.filter { $0.level == .warning } }
}

/// O resultado de um teste.
public struct TestResult: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable {
        case passed, failed, timedOut
        /// Passou do teto de saída e foi interrompido: quase sempre um laço que não termina.
        case printedTooMuch
    }

    public let index: Int
    public let test: TestCase
    public let outcome: Outcome
    /// O que o teste disse ao falhar, ou a mensagem do pânico.
    public let message: String?
    /// Os dois lados de uma comparação de valores (`assert_eq!`, `check`): o que o código do
    /// aluno deu e o que se esperava.
    public let obtained: String?
    public let expected: String?
    /// Num teste com várias comparações que falharam, cada uma com os seus dois lados.
    public let comparisons: [ValueComparison]
    /// Onde quebrou: a linha do pânico no arquivo do aluno, ou a linha do teste que reclamou.
    public let location: SourceLocation?
    /// Foi um pânico, e não uma reclamação do teste.
    public let panicked: Bool
    /// O pânico é um `fatal error:` do Go, como um deadlock.
    public let fatal: Bool
    /// O que o código imprimiu durante o teste.
    public let output: String
    /// Num teste que roda o programa inteiro, o que não bateu.
    public let mismatches: [Mismatch]
    /// A execução, num teste que roda o programa inteiro.
    public let process: ProcessResult?
    /// As reclamações do programa que apontam uma linha dele.
    public let diagnostics: [Diagnostic]
    /// Falha do app, e não do código do aluno.
    public let failure: String?

    public init(index: Int, test: TestCase, outcome: Outcome, message: String? = nil, obtained: String? = nil,
                expected: String? = nil, comparisons: [ValueComparison] = [], location: SourceLocation? = nil,
                panicked: Bool = false, fatal: Bool = false, output: String = "",
                mismatches: [Mismatch] = [], process: ProcessResult? = nil, diagnostics: [Diagnostic] = [], failure: String? = nil) {
        self.index = index
        self.test = test
        self.outcome = outcome
        self.message = message
        self.obtained = obtained
        self.expected = expected
        self.comparisons = !comparisons.isEmpty || (obtained == nil && expected == nil) ? comparisons
            : [ValueComparison(obtained: obtained ?? "", expected: expected ?? "")]
        self.location = location
        self.panicked = panicked
        self.fatal = fatal
        self.output = output
        self.mismatches = mismatches
        self.process = process
        self.diagnostics = diagnostics
        self.failure = failure
    }

    public var passed: Bool { outcome == .passed }
}

/// Uma comparação de valores que falhou.
public struct ValueComparison: Sendable, Hashable {
    /// O que foi comparado, como o teste o nomeia: `Conceito(90)`.
    public let what: String?
    public let obtained: String
    public let expected: String

    public init(_ what: String? = nil, obtained: String, expected: String) {
        self.what = what
        self.obtained = obtained
        self.expected = expected
    }
}

/// O que não bateu num teste que roda o programa inteiro.
public enum Mismatch: Sendable, Hashable {
    case stdout(expected: String, got: String)
    case status(expected: ExitRule, got: Int32)
    /// A saída de erro devia conter `expected`.
    case stderr(expected: String, got: String)
    /// O arquivo devia ter este conteúdo.
    case file(name: String, expected: String, got: String)
    /// O arquivo devia estar na pasta com este conteúdo. `existed`: estava lá antes de o programa
    /// rodar, e foi ele que o apagou ou trocou de nome.
    case missing(name: String, expected: String, existed: Bool)
    /// O arquivo não devia estar na pasta. `existed`: estava lá antes, e o programa devia tê-lo
    /// apagado; senão, foi o programa que o criou.
    case leftover(name: String, existed: Bool)
}

public enum SuiteOutcome: Sendable {
    /// Os testes rodaram; `warnings` são os avisos do compilador de um código que compilou.
    case ran([TestResult], warnings: [Diagnostic])
    /// Não compilou (ou a sintaxe foi recusada, ou o verificador que roda antes dos testes
    /// reclamou): nenhum teste rodou.
    case compileFailed([Diagnostic])
    /// O código usa o que o exercício proíbe, e nem chegou a rodar; ou passou em tudo sem usar o que
    /// ele exige, e aí `passed` traz os testes.
    case rejected([Exercise.Violation], passed: [TestResult] = [])
    /// O app não conseguiu rodar (sem compilador, disco cheio): não é culpa do código do aluno.
    case failed(String)
}

/// Uma etapa de um pipeline e o que sai dela.
public struct StageResult: Sendable, Hashable, Identifiable {
    public let index: Int
    public let command: String
    public let process: ProcessResult?
    public var id: Int { index }

    public init(index: Int, command: String, process: ProcessResult?) {
        self.index = index
        self.command = command
        self.process = process
    }
}

/// Um pipeline do fim de um exemplo, para rodar etapa por etapa: o que vem antes dele e cada
/// comando, como aparece e como roda.
public struct PipelineTrace: Sendable, Hashable {
    /// O que roda antes do pipeline (variáveis, funções, `cd`).
    public let preamble: String
    /// Cada etapa como aparece na tela, numa linha.
    public let stages: [String]
    /// Cada etapa como está no código, com as quebras de linha dela.
    public let sources: [String]

    public init(preamble: String, stages: [String], sources: [String]) {
        self.preamble = preamble
        self.stages = stages
        self.sources = sources
    }

    /// O script que roda só até a etapa `index`. O que o começo do bloco imprime fica de fora: com
    /// dois pipelines seguidos, a saída do primeiro aparecia no alto de cada etapa do segundo.
    public func script(through index: Int) -> String {
        let pipeline = sources[...index].joined(separator: " | ")
        if preamble.isEmpty { return pipeline + "\n" }
        // Depois de `&&` ou `||`, o pipeline depende do comando anterior, e nada entra entre os dois.
        if preamble.hasSuffix("&&") || preamble.hasSuffix("||") { return preamble + "\n" + pipeline + "\n" }
        // `exec`, e não `{ }` nem `( )`: as variáveis, as funções e o `cd` continuam valendo, e as
        // linhas do código ficam nos mesmos números.
        return "exec 3>&1 >/dev/null; " + preamble + "\nexec >&3 3>&-; " + pipeline + "\n"
    }
}

public extension Duration {
    /// Os segundos inteiros, para as mensagens de prazo.
    var seconds: Int { Int(components.seconds) }
}
