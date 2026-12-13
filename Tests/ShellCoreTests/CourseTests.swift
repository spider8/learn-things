import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

/// O curso nos dois idiomas. Cada teste que olha o conteúdo roda nos dois.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! ShellLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// Os campos de antes do modelo comum, para os testes continuarem legíveis.
extension TestCase {
    var name: String { title }
    var args: [String] { program?.args ?? [] }
    var stdin: String? { program?.stdin }
    var stdout: String? { program?.stdout }
    var stderr: String? { program?.stderr }
    var status: Int32 { program?.status ?? 0 }
    var files: [String: String] { program?.files ?? [:] }
}
let allExercises = AppLanguage.allCases.flatMap { courses[$0]!.exercises }
/// Os exercícios com script para escrever e testes para passar; os de previsão ficam de fora.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise: CustomTestStringConvertible {
    /// `en/ola`: o mesmo id existe nos dois idiomas.
    var tag: String { language.rawValue + "/" + id }
    public var testDescription: String { tag }
}

@Suite struct CourseLoading {
    @Test func everyExerciseHasWhatItNeeds() throws {
        #expect(!course.exercises.isEmpty)
        for exercise in graded {
            #expect(!exercise.tests.isEmpty, "\(exercise.tag) sem testes")
            #expect(!exercise.hints.isEmpty, "\(exercise.tag) sem dicas")
            #expect(exercise.tests.allSatisfy { !$0.name.isEmpty }, "\(exercise.tag): teste sem nome")
        }
        for exercise in allExercises {
            #expect(exercise.starter.hasPrefix("#!/bin/bash\n"), "\(exercise.tag): o script começa pelo shebang")
            let data = courses[exercise.language]!.dataFiles
            for name in exercise.data {
                #expect(data[name] != nil, "\(exercise.tag): o arquivo de dados \(name) não existe")
            }
        }
        for exercise in predictions {
            let prediction = try #require(exercise.prediction)
            #expect(prediction.options.count >= 3, "\(exercise.tag): poucas opções")
            #expect(Set(prediction.options.map(\.id)).count == prediction.options.count)
        }
    }

    @Test func exerciseIdsAndFilesAreUnique() {
        for course in courses.values {
            let ids = course.exercises.map(\.id)
            #expect(Set(ids).count == ids.count)
            let files = course.exercises.map(\.fileName)
            #expect(Set(files).count == files.count, "\(course.language): dois exercícios com o mesmo arquivo")
            #expect(files.allSatisfy { $0.hasSuffix(".sh") })
        }
    }

    @Test func forbiddenWordsIgnoreCommentsAndStrings() throws {
        let exercise = Exercise(id: "x", chapter: "x", language: .pt, fileName: "x.sh", title: "", concept: "",
                                kind: .refactor, summary: "", hints: [], starter: "", solution: "", testSource: "", tests: [],
                                forbidden: [.init(word: "cat", reason: "")], prediction: nil, data: [], options: [:])
        let code = """
        # cat no comentário
        echo "cat" 'cat'
        grep x <<EOF
        cat
        EOF
        concat=1
        cat arquivo | wc -l
        """
        #expect(ShellLanguage().violations(of: exercise, in: code).map(\.line) == [7])
    }
}

@Suite struct Grading {
    /// A solução de referência passa em todos os testes, pelo mesmo caminho que o app usa.
    @Test(arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = ShellRunner(language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.solution, data: courses[exercise.language]!.dataFiles)
        guard case .ran(let results, _) = outcome else {
            Issue.record("\(exercise.tag): a solução não rodou: \(outcome)")
            return
        }
        for result in results where !result.passed {
            Issue.record("\(exercise.tag) · \(result.test.name): \(result.outcome) \(result.mismatches) \(result.process?.stderr ?? "")")
        }
    }

    /// O script inicial não passa em tudo: o exercício tem o que fazer. Um de refatorar começa
    /// passando, mas com o que ele proíbe.
    @Test(arguments: graded)
    func starterFails(_ exercise: Exercise) async {
        let runner = ShellRunner(language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.starter, data: courses[exercise.language]!.dataFiles)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): só um Conserte começa com erro de sintaxe")
            #expect(errors.first.flatMap { ShellLanguage().glossary(for: $0, in: exercise.language) } != nil,
                    "\(exercise.tag): sem explicação para \(errors.first?.message ?? "")")
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): o script inicial já passa em tudo")
            #expect(exercise.kind != .refactor, "\(exercise.tag): o script inicial não usa o que é proibido")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): só um exercício de refatorar começa com palavra proibida")
            let passes = await runner.test(exercise, code: exercise.starter, data: courses[exercise.language]!.dataFiles,
                                           enforcing: false)
            if case .ran(let results, _) = passes {
                #expect(results.allSatisfy { $0.passed }, "\(exercise.tag): o script a refatorar já devia funcionar")
            } else {
                Issue.record("\(exercise.tag): o script a refatorar não rodou: \(passes)")
            }
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
        #expect(ShellLanguage().violations(of: exercise, in: exercise.solution).isEmpty, "\(exercise.tag): a solução usa o que é proibido")
    }

    /// Respostas erradas mas plausíveis, em `WrongAnswers/<idioma>/<exercício>/`, não podem passar.
    /// Os dois idiomas têm as mesmas, com os mesmos nomes de arquivo.
    @Test(arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = ShellRunner(language: language)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent(language == .pt ? "en" : "pt")
        var checked = 0
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) where !id.hasPrefix(".") {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) sem exercício")
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".sh") }
            let mirror = (try? FileManager.default.contentsOfDirectory(atPath: other.appendingPathComponent(id).path)) ?? []
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".sh") }), "\(id): as respostas erradas dos dois idiomas não batem")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent(id).appendingPathComponent(file), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code, data: courses[language]!.dataFiles)
                switch outcome {
                case .ran(let results, _):
                    #expect(results.contains { !$0.passed }, "\(language.rawValue)/\(id)/\(file) passou em todos os testes")
                case .compileFailed(let errors):
                    Issue.record("\(language.rawValue)/\(id)/\(file) tem erro de sintaxe, não testa nada: \(errors.map(\.message))")
                case .rejected, .failed:
                    break
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }
}

/// A resposta certa de cada previsão é o que o bash faz de verdade com o script.
@Test(arguments: predictions)
func predictionMatchesBash(_ exercise: Exercise) async throws {
    let expect = try #require(exercise.prediction?.expect)
    let outcome = await ShellRunner(language: exercise.language)
        .run(exercise.starter, fileName: exercise.fileName, files: courses[exercise.language]!.dataFiles)
    let process = try #require(outcome.process, "\(exercise.tag) não rodou: \(outcome.errors.map(\.message))")
    #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
    #expect(process.status == (expect.status ?? 0), "\(exercise.tag) terminou com \(process.status)")
    if let text = expect.stderr {
        #expect(process.stderr.contains(text), "\(exercise.tag): saída de erro \(process.stderr)")
    } else {
        #expect(process.stderr.isEmpty, "\(exercise.tag): saída de erro \(process.stderr)")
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

/// Todo exemplo dos capítulos faz o que o texto promete: termina com 0 e sem nada na saída de
/// erro, a menos que seja `falha` (termina com outro código) ou `erro:` (a saída de erro tem o
/// trecho). Quando há pipeline, a última etapa dá a mesma saída que o exemplo inteiro.
@Suite struct ChapterExamples {
    @Test(arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = ShellRunner(language: language)
        let files = courses[language]!.dataFiles
        var ran = 0
        for chapter in courses[language]!.chapters {
            for (index, example) in ShellLanguage().examples(in: chapter.text).enumerated() where example.runnable {
                let name = "\(language.rawValue)/\(chapter.id), exemplo \(index + 1)"
                let outcome = await runner.run(example.source, fileName: ShellLanguage().exampleFile(in: language), files: files)
                guard let process = outcome.process else {
                    Issue.record("\(name) não rodou: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
                    continue
                }
                #expect(!process.timedOut, "\(name) passou do tempo")
                if example.fails {
                    #expect(process.status != 0, "\(name) devia falhar")
                } else {
                    #expect(process.status == 0, "\(name) terminou com \(process.status): \(process.stderr)")
                }
                if let text = example.expectedError {
                    #expect(process.stderr.contains(text), "\(name): esperava \(text), veio \(process.stderr)")
                } else if !example.fails {
                    #expect(process.stderr.isEmpty, "\(name): saída de erro \(process.stderr)")
                }
                if let trace = example.pipeline {
                    let stages = await runner.stages(trace, files: files)
                    #expect(stages.last?.process?.stdout == process.stdout, "\(name): a última etapa não bate com o exemplo")
                }
                ran += 1
            }
        }
        #expect(ran > 0)
    }
}
