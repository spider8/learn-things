import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

/// Precisa do Go instalado: sem ele os testes que compilam são pulados. O mesmo caminho do app,
/// mas síncrono, porque uma global não pode esperar.
let toolchain: GoToolchain? = GoToolchain.candidates().lazy.compactMap { url -> GoToolchain? in
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
    let process = Process()
    let pipe = Pipe()
    process.executableURL = url
    process.arguments = ["version"]
    process.environment = GoToolchain.environment(for: url)
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let version = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0, version.hasPrefix("go version ") else { return nil }
    let found = GoToolchain(go: url, version: version.trimmingCharacters(in: .whitespacesAndNewlines))
    return found.isSupported ? found : nil
}.first
/// O curso nos dois idiomas. Cada teste que olha o conteúdo roda nos dois.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! GoLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// O atalho de antes do modelo comum, para os testes continuarem legíveis.
extension GoRunner {
    func test(_ exercise: Exercise, code: String) async -> SuiteOutcome {
        await test(exercise, code: code, course: courses[exercise.language]!)
    }
}
let allExercises = AppLanguage.allCases.flatMap { courses[$0]!.exercises }
/// Os exercícios com arquivo para escrever e testes para passar; os de previsão ficam de fora.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise {
    /// `en/dividir`: o mesmo id existe nos dois idiomas.
    var tag: String { language.rawValue + "/" + id }
}

@Suite struct CourseLoading {
    @Test func everyExerciseHasTests() throws {
        #expect(!course.exercises.isEmpty)
        for exercise in graded {
            #expect(!exercise.tests.isEmpty, "\(exercise.tag) sem testes")
            #expect(!exercise.hints.isEmpty, "\(exercise.tag) sem dicas")
            #expect(exercise.starter.hasPrefix("package main") || exercise.starter.hasPrefix("//"),
                    "\(exercise.tag): o arquivo começa pelo package")
        }
        for exercise in predictions {
            let prediction = try #require(exercise.prediction)
            #expect(prediction.options.count >= 3, "\(exercise.tag): poucas opções")
            #expect(Set(prediction.options.map(\.id)).count == prediction.options.count)
            let expect = prediction.expect
            #expect([expect.error != nil, expect.output != nil, expect.panics == true].filter { $0 }.count == 1,
                    "\(exercise.tag): a expectativa diz uma coisa só")
        }
    }

    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = try #require(course.exercises.first { !$0.forbidden.isEmpty })
        let word = exercise.forbidden[0].word
        #expect(GoLanguage().violations(of: exercise, in: "// \(word)\ns := \"\(word)\"\nx := 1").isEmpty)
        #expect(GoLanguage().violations(of: exercise, in: "a := \(word)ar()\nb := x.\(word)(1)").map(\.line) == [2])
    }

    @Test func exerciseIdsAndFilesAreUnique() {
        for course in courses.values {
            let ids = course.exercises.map(\.id)
            #expect(Set(ids).count == ids.count)
            let files = course.exercises.map(\.fileName)
            #expect(Set(files).count == files.count, "\(course.language): dois exercícios com o mesmo arquivo")
        }
    }

    /// Os testes que o `go test` vai rodar são todos os que o app lista.
    @Test func everyTestFunctionIsListed() {
        for exercise in graded {
            let declared = exercise.testSource.matches(of: /(?m)^func (Test\w*)\(/).map { String($0.output.1) }
            #expect(declared == exercise.tests.map(\.function), "\(exercise.tag)")
        }
    }

    @Test func testNamesComeFromComments() {
        let cases = GoLanguage.parseTests("""
        package main

        import "testing"

        // Soma dois números
        func TestSoma(t *testing.T) {}

        func TestSemTitulo(t *testing.T) {}

        func ajuda() {}
        """)
        #expect(cases == [TestCase(title: "Soma dois números", function: "TestSoma"),
                          TestCase(title: "SemTitulo", function: "TestSemTitulo")])
    }
}

@Suite(.serialized) struct Grading {
    /// A solução de referência passa em todos os testes, pelo mesmo caminho que o app usa.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = GoRunner(toolchain: toolchain!, language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.solution)
        guard case .ran(let results, _) = outcome else {
            Issue.record("\(exercise.tag): a solução não rodou: \(outcome)")
            return
        }
        for result in results where !result.passed {
            Issue.record("\(exercise.tag) · \(result.test.title): \(result.message ?? "") \(result.obtained ?? "") \(result.expected ?? "")")
        }
    }

    /// O código inicial não passa em tudo: o exercício tem o que fazer.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func starterFails(_ exercise: Exercise) async {
        let runner = GoRunner(toolchain: toolchain!, language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.starter)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): o código inicial de um exercício de escrever deve compilar")
            // O primeiro erro que o aluno vê tem explicação.
            #expect(errors.first.flatMap { GoLanguage().glossary(for: $0, in: exercise.language) } != nil, "\(exercise.tag): sem explicação para \(errors.first?.message ?? "")")
            // Uma dica que cita a mensagem ("O compilador diz `…`", "The compiler says `…`") fala do
            // erro que o código dá.
            for hint in exercise.hints {
                if let match = hint.firstMatch(of: /(?:O (?:compilador|go vet) diz|(?:The compiler|go vet) says) `([^`]+)`/) {
                    let cited = String(match.1)
                    #expect(errors.contains { $0.message.contains(cited) },
                            "\(exercise.tag): uma dica cita \(cited), veio \(errors.map(\.message))")
                }
            }
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): o código inicial já passa em tudo")
            #expect(exercise.kind != .fix, "\(exercise.tag): um Faça compilar começa sem compilar")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): só um exercício de refatorar começa com palavra proibida")
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
    }

    /// Respostas erradas mas plausíveis, em `WrongAnswers/<idioma>/<exercício>/`, não podem passar.
    /// Os dois idiomas têm as mesmas, com os mesmos nomes de arquivo.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = GoRunner(toolchain: toolchain!, language: language)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent(language == .pt ? "en" : "pt")
        var checked = 0
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) where !id.hasPrefix(".") {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) sem exercício")
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".go") }
            let mirror = (try? FileManager.default.contentsOfDirectory(atPath: other.appendingPathComponent(id).path)) ?? []
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".go") }), "\(id): as respostas erradas dos dois idiomas não batem")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent(id).appendingPathComponent(file), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code)
                if case .ran(let results, _) = outcome, results.allSatisfy(\.passed) {
                    Issue.record("\(language.rawValue)/\(id)/\(file) passou em todos os testes")
                }
                if case .compileFailed(let errors) = outcome {
                    Issue.record("\(language.rawValue)/\(id)/\(file) nem compila, não testa nada: \(errors.map(\.message))")
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }
}

/// A resposta certa de cada previsão é o que o Go faz de verdade com o programa.
@Suite(.serialized) struct Predictions {
    @Test(.enabled(if: toolchain != nil), arguments: predictions)
    func answerMatchesTheCompiler(_ exercise: Exercise) async throws {
        let expect = try #require(exercise.prediction?.expect)
        let outcome = await GoRunner(toolchain: toolchain!, language: exercise.language).run(exercise.starter, fileName: exercise.fileName)
        if let error = expect.error {
            #expect(outcome.errors.first?.message.contains(error) == true,
                    "\(exercise.tag): esperava \(error), veio \(outcome.errors.map(\.message))")
        } else {
            let process = try #require(outcome.process, "\(exercise.tag) não compilou: \(outcome.errors.map(\.message))")
            if expect.panics == true {
                let panic = try #require(outcome.panic, "\(exercise.tag) devia entrar em pânico")
                if let text = expect.panic {
                    #expect(panic.message.contains(text), "\(exercise.tag): pânico \(panic.message)")
                }
            } else {
                #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
                #expect(process.status == 0)
            }
        }
    }
}

/// O leitor de capítulos só entende títulos `## `: um `###` ou `#` apareceria como texto.
@Test(arguments: AppLanguage.allCases) func headingsAreSecondLevel(_ language: AppLanguage) {
    for chapter in courses[language]!.chapters {
        var inCode = false
        for line in chapter.text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") { inCode.toggle(); continue }
            if !inCode, trimmed.hasPrefix("#") {
                #expect(trimmed.hasPrefix("## "), "\(chapter.id): \(trimmed)")
            }
        }
    }
}

/// Todo diagrama de memória dos capítulos se lê sem erro.
@Test(arguments: AppLanguage.allCases) func everyMemoryDiagramParses(_ language: AppLanguage) throws {
    for chapter in courses[language]!.chapters {
        for example in GoLanguage().examples(in: chapter.text) where example.language == "memoria" {
            #expect(throws: Never.self, "\(chapter.id)") { try MemoryDiagram(example.display) }
            // Até aqui o bloco cabe ao lado da pilha na janela padrão; passou disso, o leitor
            // precisa rolar o desenho de lado.
            for step in (try? MemoryDiagram(example.display))?.steps ?? [] {
                for block in step.heap {
                    #expect(block.cells.count <= 18, "\(chapter.id): o bloco \(block.id) tem \(block.cells.count) células")
                }
            }
        }
    }
}

/// Todo exemplo dos capítulos faz o que o texto promete: compila e roda sem erro, entra em
/// pânico quando é `should_panic`, não compila quando é `compile_fail`, e só o `go vet` reclama
/// quando é `aviso`.
@Suite(.serialized) struct ChapterExamples {
    static func examples(_ language: AppLanguage) -> [(chapter: String, index: Int, example: CodeExample)] {
        courses[language]!.chapters.flatMap { chapter in
            GoLanguage().examples(in: chapter.text).enumerated().map { (chapter.id, $0.offset + 1, $0.element) }
        }
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = GoRunner(toolchain: toolchain!, language: language)
        var ran = 0
        for (chapter, index, example) in Self.examples(language) where example.runnable {
            let outcome = await runner.run(example.source)
            let name = "\(language.rawValue)/\(chapter), exemplo \(index)"
            switch example.mode {
            case .compileFail:
                #expect(!outcome.ran, "\(name) devia não compilar")
                if let text = example.expectedError {
                    #expect(outcome.errors.first?.message.contains(text) == true,
                            "\(name): esperava \(text), veio \(outcome.errors.map(\.message))")
                }
            case .run:
                guard let process = outcome.process else {
                    Issue.record("\(name) não compilou: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
                    continue
                }
                if example.panics {
                    #expect(outcome.panic != nil, "\(name) devia entrar em pânico")
                } else {
                    #expect(process.status == 0 && !process.timedOut, "\(name) terminou com \(process.status): \(process.stderr)")
                }
                #expect(outcome.warnings.isEmpty != example.warns, "\(name): avisos \(outcome.warnings.map(\.message))")
            case .display:
                break
            }
            ran += 1
        }
        #expect(ran > 0)
    }
}
