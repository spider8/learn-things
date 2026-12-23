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
    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = try #require(course.exercises.first { !$0.forbidden.isEmpty })
        let word = exercise.forbidden[0].word
        #expect(RustLanguage().violations(of: exercise, in: "// \(word)\nlet s = \"\(word)\";\nlet x = 1;").isEmpty)
        #expect(RustLanguage().violations(of: exercise, in: "let a = \(word)ar();\nlet b = x.\(word)();").map(\.line) == [2])
    }

    /// A resposta certa das previsões muda de lugar: toda posição é a certa em alguma, e
    /// nenhuma em mais de um terço, senão marcar sempre a mesma rende acertos.
    @Test(arguments: AppLanguage.allCases)
    func answerPositionsVary(_ language: AppLanguage) {
        let prediction = courses[language]!.exercises.compactMap(\.prediction)
        let positions = prediction.compactMap { p in p.options.firstIndex { $0.id == p.answer } }
        let counts = Dictionary(grouping: positions, by: \.self).mapValues(\.count)
        let fewest = prediction.map(\.options.count).min() ?? 0
        #expect(Set(counts.keys).isSuperset(of: 0..<fewest), "\(language): posições certas \(counts)")
        #expect(counts.values.allSatisfy { $0 * 3 <= positions.count }, "\(language): posições certas \(counts)")
    }

    /// O motivo de uma palavra proibida ou obrigatória aparece como frase solta no cartão da recusa.
    @Test func ruleReasonsAreSentences() {
        for exercise in allExercises {
            for rule in exercise.forbidden + exercise.required {
                #expect(rule.reason.first?.isLowercase == false && rule.reason.hasSuffix("."), "\(exercise.tag) · \(rule.word): \(rule.reason)")
            }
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
        guard case .ran(let results, let warnings) = outcome else {
            Issue.record("\(exercise.tag): a solução não rodou: \(outcome)")
            return
        }
        // Um aviso na solução mostrada, ou no arquivo de testes, não ensina nada.
        #expect(warnings.isEmpty, "\(exercise.tag): \(warnings.map(\.rendered).joined(separator: "\n"))")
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

    /// Respostas certas diferentes da solução, em `RightAnswers/<idioma>/<exercício>/`, precisam
    /// passar: são a prova de que uma regra sobre o texto do código não recusa quem acertou de
    /// outro jeito.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func rightAnswersAreAccepted(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("RightAnswers")
        let runner = RustRunner(toolchain: toolchain!)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent((language == .pt ? AppLanguage.en : .pt).rawValue)
        func files(_ url: URL) throws -> Set<String> {
            Set(try FileManager.default.subpathsOfDirectory(atPath: url.path).filter { $0.hasSuffix(".rs") })
        }
        let answers = try files(dir)
        #expect(try !answers.isEmpty && answers == files(other), "as respostas certas dos dois idiomas diferem")
        for file in answers.sorted() {
            let id = (file as NSString).deletingLastPathComponent
            let exercise = try #require(courses[language]!.exercise(id: id), "RightAnswers/\(language.rawValue)/\(id) sem exercício")
            let code = try String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8)
            let outcome = await runner.test(exercise, code: code)
            guard case .ran(let results, _) = outcome, results.allSatisfy(\.passed) else {
                Issue.record("\(language.rawValue)/\(file) foi recusada: \(outcome)")
                continue
            }
        }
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
