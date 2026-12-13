import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

/// Precisa do Rust instalado: sem ele os testes que compilam são pulados. O mesmo caminho do
/// app, mas síncrono, porque uma global não pode esperar.
let toolchain: RustToolchain? = RustToolchain.candidates().lazy.compactMap { url -> RustToolchain? in
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
    let process = Process()
    let pipe = Pipe()
    process.executableURL = url
    process.arguments = ["--version"]
    process.environment = RustToolchain.environment(for: url)
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let version = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0, version.hasPrefix("rustc ") else { return nil }
    return RustToolchain(rustc: url, version: version.trimmingCharacters(in: .whitespacesAndNewlines))
}.first
/// O curso nos dois idiomas. Cada teste que olha o conteúdo roda nos dois.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! RustLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// Os atalhos de antes do modelo comum, para os testes continuarem legíveis.
extension RustRunner {
    func run(_ code: String, fileName: String = "main.rs", stdin: String? = nil) async -> RunOutcome {
        await run(Program(code: code, fileName: fileName, stdin: stdin))
    }

    func test(_ exercise: Exercise, code: String) async -> SuiteOutcome {
        await test(exercise, code: code, course: courses[exercise.language]!)
    }
}
let allExercises = AppLanguage.allCases.flatMap { courses[$0]!.exercises }
/// Os exercícios com arquivo para escrever e testes para passar; os de previsão ficam de fora.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise {
    /// `en/forno`: o mesmo id existe nos dois idiomas.
    var tag: String { (language == .en ? "en/" : "pt/") + id }
}

@Suite struct CourseLoading {
    @Test(arguments: AppLanguage.allCases)
    func finishingOutOfOrder(_ language: AppLanguage) throws {
        let course = try #require(courses[language])
        let first = try #require(course.exercises.first)
        let last = try #require(course.exercises.last)
        let count = course.exercises.count
        #expect(course.successMessage(after: last, solvedCount: 1) ==
                language.t("\(count - 1) exercises left.", "Faltam \(count - 1) exercícios."))
        #expect(course.successMessage(after: last, solvedCount: count - 1) ==
                language.t("1 exercise left.", "Falta 1 exercício."))
        let next = try #require(course.next(after: first))
        #expect(course.successMessage(after: first, solvedCount: 1).contains(next.title))
        for exercise in [first, last] {
            #expect(course.successMessage(after: exercise, solvedCount: count) ==
                    language.t("You have finished every exercise.", "Você terminou todos os exercícios."))
        }
    }

    @Test func everyExerciseHasTests() throws {
        #expect(!course.exercises.isEmpty)
        for exercise in graded {
            #expect(!exercise.tests.isEmpty, "\(exercise.tag) sem testes")
            #expect(!exercise.hints.isEmpty, "\(exercise.tag) sem dicas")
        }
        for exercise in predictions {
            let prediction = try #require(exercise.prediction)
            #expect(prediction.options.count >= 3, "\(exercise.id): poucas opções")
            #expect(Set(prediction.options.map(\.id)).count == prediction.options.count)
            let expect = prediction.expect
            #expect([expect.error != nil, expect.output != nil, expect.panics == true].filter { $0 }.count == 1,
                    "\(exercise.id): a expectativa diz uma coisa só")
        }
    }

    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = try #require(course.exercises.first { !$0.forbidden.isEmpty })
        let word = exercise.forbidden[0].word
        #expect(RustLanguage().violations(of: exercise, in: "// \(word)\nlet s = \"\(word)\";\nlet x = 1;").isEmpty)
        #expect(RustLanguage().violations(of: exercise, in: "let a = \(word)ar();\nlet b = x.\(word)();").map(\.line) == [2])
    }

    @Test func exerciseIdsAreUnique() {
        for course in courses.values {
            let ids = course.exercises.map(\.id)
            #expect(Set(ids).count == ids.count)
        }
    }

    @Test func testNamesComeFromDocComments() {
        let cases = RustLanguage.parseTests("""
        use super::*;

        /// Soma dois números
        #[test]
        fn soma() {}

        #[test]
        #[should_panic]
        fn sem_titulo() {}
        """)
        #expect(cases == [TestCase(title: "Soma dois números", function: "soma"),
                          TestCase(title: "sem titulo", function: "sem_titulo")])
    }
}

@Suite(.serialized) struct Grading {
    /// A solução de referência passa em todos os testes, pelo mesmo caminho que o app usa.
    @Test(.enabled(if: toolchain != nil), arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = RustRunner(toolchain: toolchain!)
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
        let runner = RustRunner(toolchain: toolchain!)
        let outcome = await runner.test(exercise, code: exercise.starter)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): o código inicial de um exercício de escrever deve compilar")
            // O código citado no conceito é o primeiro erro, e uma dica que diz "O E0xxx diz…" fala
            // de um erro que o código inicial dá (outras dicas podem citar o erro de um conserto errado).
            let codes = errors.compactMap(\.code)
            if let cited = errorCode(in: exercise.concept) {
                #expect(codes.first == cited, "\(exercise.tag): o conceito cita \(cited), o rustc deu \(codes)")
            }
            // "O E0382 diz…" no português, "E0382 says…" no inglês.
            for hint in exercise.hints {
                let match = hint.firstMatch(of: /O (E0\d{3}) diz/)?.1 ?? hint.firstMatch(of: /(E0\d{3}) says/)?.1
                if let match {
                    let cited = String(match)
                    #expect(codes.contains(cited), "\(exercise.tag): uma dica cita \(cited), o rustc deu \(codes)")
                }
            }
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): o código inicial já passa em tudo")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): só um exercício de refatorar começa com palavra proibida")
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
    }

    /// Respostas erradas mas plausíveis, em `WrongAnswers/<idioma>/<exercício>/`, não podem
    /// passar. As dos dois idiomas têm os mesmos nomes de arquivo e a mesma ideia errada; uma
    /// resposta inglesa que nem compila não provaria nada, por isso ela precisa compilar sempre
    /// que a portuguesa compila.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = RustRunner(toolchain: toolchain!)
        var checked = 0
        let dir = folder.appendingPathComponent(language.rawValue)
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) sem exercício")
            let other = language == .pt ? AppLanguage.en : .pt
            let mirror = try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("\(other.rawValue)/\(id)").path)
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".rs") }
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".rs") }), "\(id): as respostas erradas dos dois idiomas diferem")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent("\(id)/\(file)"), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code)
                switch outcome {
                case .ran(let results, _):
                    let allPassed = results.allSatisfy(\.passed)
                    #expect(!allPassed, "\(language.rawValue)/\(id)/\(file) passou em todos os testes")
                case .compileFailed(let errors):
                    #expect(exercise.kind == .fix, "\(language.rawValue)/\(id)/\(file) nem compila: \(errors.map(\.message))")
                case .rejected:
                    break
                case .failed(let message):
                    Issue.record("\(language.rawValue)/\(id)/\(file): \(message)")
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }
}

/// A resposta certa de cada previsão é o que o rustc faz de verdade com o programa.
@Suite(.serialized) struct Predictions {
    @Test(.enabled(if: toolchain != nil), arguments: predictions)
    func answerMatchesTheCompiler(_ exercise: Exercise) async throws {
        let expect = try #require(exercise.prediction?.expect)
        let outcome = await RustRunner(toolchain: toolchain!).run(exercise.starter, fileName: exercise.fileName)
        if let code = expect.error {
            #expect(outcome.errors.first?.code == code,
                    "\(exercise.tag): esperava \(code), veio \(outcome.errors.map { $0.code ?? $0.message })")
        } else {
            let process = try #require(outcome.process, "\(exercise.tag) não compilou: \(outcome.errors.map(\.message))")
            if expect.panics == true {
                #expect(outcome.panic != nil, "\(exercise.tag) devia entrar em pânico")
            } else {
                #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
                #expect(process.status == 0)
            }
        }
    }
}

/// O primeiro código de erro (`E0277`) que um texto cita.
func errorCode(in text: String) -> String? {
    text.firstMatch(of: /E0\d{3}/).map { String($0.output) }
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
    var parsed = 0
    for chapter in courses[language]!.chapters {
        for example in RustLanguage().examples(in: chapter.text) where example.language == "memoria" {
            #expect(throws: Never.self, "\(chapter.id)") { try MemoryDiagram(example.display) }
            // Até aqui o bloco cabe ao lado da pilha na janela padrão; passou disso, o leitor
            // precisa rolar o desenho de lado.
            for step in (try? MemoryDiagram(example.display))?.steps ?? [] {
                for block in step.heap {
                    #expect(block.cells.count <= 18, "\(chapter.id): o bloco \(block.id) tem \(block.cells.count) células")
                }
            }
            parsed += 1
        }
    }
    #expect(parsed > 0)
}

/// Todo exemplo dos capítulos faz o que o texto promete: compila e roda sem erro, entra em
/// pânico quando é `should_panic`, e não compila quando é `compile_fail`.
@Suite(.serialized) struct ChapterExamples {
    static func examples(_ language: AppLanguage) -> [(chapter: String, index: Int, example: CodeExample)] {
        courses[language]!.chapters.flatMap { chapter in
            RustLanguage().examples(in: chapter.text).enumerated().map { (chapter.id, $0.offset + 1, $0.element) }
        }
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = RustRunner(toolchain: toolchain!)
        var ran = 0
        for (chapter, index, example) in Self.examples(language) where example.runnable {
            let outcome = await runner.run(example.source)
            let name = "\(language.rawValue)/\(chapter), exemplo \(index)"
            switch example.mode {
            case .compileFail:
                #expect(!outcome.ran, "\(name) devia não compilar")
                if let code = example.expectedError {
                    #expect(outcome.errors.first?.code == code,
                            "\(name): esperava \(code), veio \(outcome.errors.map { $0.code ?? $0.message })")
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
