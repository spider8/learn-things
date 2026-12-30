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
    var status: ExitRule { program?.status ?? 0 }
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
    /// O motivo de uma regra aparece sozinho no resultado dos testes: é uma frase inteira.
    @Test(arguments: AppLanguage.allCases) func ruleReasonsAreSentences(_ language: AppLanguage) throws {
        for exercise in try #require(courses[language]).exercises {
            for rule in exercise.forbidden + exercise.required {
                #expect(rule.reason.first?.isLowercase == false && rule.reason.last == ".", "\(exercise.id): \(rule.reason)")
            }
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
    /// A solução de referência passa em todos os testes, pelo mesmo caminho que o app usa. Num
    /// teste que termina com 0 sem esperar nada na saída de erro, ela não escreve nada lá: o
    /// corretor só procura um trecho, e um `08: value too great for base` passaria calado.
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
        for result in results where result.test.stderr == nil && result.test.status.accepts(0) {
            #expect(result.process?.stderr.isEmpty ?? true, "\(exercise.tag) · \(result.test.name): saída de erro \(result.process?.stderr ?? "")")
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

    /// Respostas certas que não são a de referência: a contagem alinhada de outro jeito, ou sem alinhar.
    @Test(arguments: AppLanguage.allCases, [
        ("paginas-mais-pedidas", #"awk '{ n[$7]++ } END { for (p in n) print n[p], p }' access.log | sort -k1,1nr -k2,2 | head -n "$1""#),
        ("contar-por-extensao", #"find "$1" -type f -name '*.*' | sed 's/.*\.//' | tr A-Z a-z | sort | uniq -c | sort -k1,1nr -k2,2 | sed 's/^ *//'"#),
        ("grava-sem-estragar", "[ -f \"$1\" ] || exit 1\nt=$(mktemp \"$1.XXXXXX\") && sort \"$1\" > \"$t\" && mv \"$t\" \"$1\""),
        ("grava-sem-estragar", "if [ ! -f \"$1\" ]; then echo oi >&2; exit 3; fi\nt=$(mktemp \"$1.XXXXXX\")\nsort \"$1\" > \"$t\"\nmv \"$t\" \"$1\""),
        ("regiao-por-argumento", "set -o pipefail\ngrep -h \"^[^,]*,$1,\" *.csv | cut -d, -f3,4 | tr , ' '"),
        // Laços que filtram terminam com o código da última linha lida.
        ("regiao-por-argumento", #"while IFS=, read -r d r p q x; do [ "$r" = "$1" ] && printf '%s %s\n' "$p" "$q"; done < <(cat *.csv)"#),
        ("logins-numa-linha", #"n=0; while IFS=: read -r u a; do [[ $a == */"$1" ]] && { [ $n -gt 0 ] && printf ,; printf %s "$u"; n=1; }; done < <(cat us*.txt); [ $n = 1 ] && echo"#),
        ("ao-contrario", #"a=("$@"); i=$#; while [ $i -gt 0 ] && i=$((i-1)); do printf '%s\n' "${a[$i]}"; done; [ $# -gt 9 ] && echo muitos"#),
        ("linhas-do-meio", #"head -n "$2" "$3" | tail -n +"$1""#),
        ("acoes-por-usuario", #"grep -o 'user=[^ ]*' "$1" | cut -d= -f2 | sort | uniq -c | awk '{ print $2, $1 }'"#),
        ("acessos-do-ip", #"awk -v ip="$1" '$1 == ip { n++ } END { print n + 0; exit !n }' access.log"#),
        ("emails-no-texto", "grep -oE '[A-Za-z0-9_.-]+@([A-Za-z0-9-]+\\.)+[A-Za-z]+'"),
        ("emails-no-texto", #"awk '{ while (match($0, /[A-Za-z0-9._-]+@[A-Za-z0-9.-]+\.[A-Za-z]+/)) { print substr($0, RSTART, RLENGTH); $0 = substr($0, RSTART + RLENGTH) } }'"#),
        ("conte-sem-laco", #"awk -v n="$1" '$3 == n { t++ } END { print t + 0 }' app.log"#),
        ("apagar-temporarios", #"find "$1" -type f -name '*.tmp' -print0 | xargs -0 rm -f"#),
        ("apagar-temporarios", #"find "$1" -type f -name '*.tmp' | while IFS= read -r f; do rm "$f"; done"#),
        ("logins-por-shell", #"cut -d: -f6 "$1" | sort -u | while read -r s; do echo "$s: $(grep ":$s\$" "$1" | cut -d: -f1 | sort | paste -s -d, -)"; done"#),
        ("grava-sem-estragar", "t=$(mktemp \"$1.XXXXXX\") || exit\nif sort \"$1\" > \"$t\"; then mv -f \"$t\" \"$1\"; else rm \"$t\"; exit 1; fi"),
    ])
    func otherRightAnswersPass(_ language: AppLanguage, _ answer: (id: String, code: String)) async throws {
        let course = try #require(courses[language])
        let exercise = try #require(course.exercise(id: answer.id))
        guard case .ran(let results, _) = await ShellRunner(language: language).test(exercise, code: answer.code, data: course.dataFiles) else {
            Issue.record("\(exercise.tag) não rodou")
            return
        }
        for result in results { #expect(result.passed, "\(exercise.tag) · \(result.test.name): \(result.mismatches)") }
    }

    /// Na trava, quem decide é o código do `mkdir`, escrito como for; conferir a pasta antes não conta.
    @Test(arguments: AppLanguage.allCases)
    func theLockIsDecidedByMkdir(_ language: AppLanguage) async throws {
        let exercise = try #require(courses[language]?.exercise(id: "trava"))
        let (lock, busy) = language == .pt ? ("trava", "já está rodando") : ("lock", "already running")
        func passes(_ take: String) async -> Bool {
            let code = take.replacingOccurrences(of: "LOCK", with: lock).replacingOccurrences(of: "BUSY", with: "{ echo '\(busy)' >&2; exit 1; }")
                + "\n\"$@\"\ncode=$?\nrmdir \(lock)\nexit $code"
            guard case .ran(let results, _) = await ShellRunner(language: language).test(exercise, code: code, data: [:]) else { return false }
            return results.allSatisfy(\.passed)
        }
        for take in ["mkdir LOCK 2> /dev/null || BUSY", "if ! mkdir LOCK 2> /dev/null; then BUSY; fi", "mkdir LOCK 2> /dev/null\nif [ $? -ne 0 ]; then BUSY; fi",
                     "mkdir \"LOCK\" 2> /dev/null; code=$?\n[ $code = 0 ] || BUSY", "take() { mkdir LOCK 2> /dev/null; }\ntake || BUSY",
                     "take() {\n  mkdir LOCK 2> /dev/null\n}\nif ! take; then BUSY; fi", "[ -d LOCK ] && BUSY\nmkdir LOCK || BUSY"] {
            #expect(await passes(take), "\(exercise.tag) recusou \(take)")
        }
        for take in ["[ -d LOCK ] && BUSY\nmkdir LOCK", "if test -e LOCK; then BUSY; fi\nmkdir -p LOCK 2> /dev/null", "if [ ! -d LOCK ]; then mkdir LOCK; else BUSY; fi"] {
            #expect(await !passes(take), "\(exercise.tag) aceitou \(take)")
        }
    }

    /// O `set -euo pipefail` que o enunciado manda manter vale escrito de qualquer jeito, desde que
    /// as três opções fiquem ligadas.
    @Test(arguments: graded.filter { $0.solution.contains("set -euo pipefail") && !$0.required.isEmpty })
    func strictModeCountsInAnySpelling(_ exercise: Exercise) async {
        let runner = ShellRunner(language: exercise.language)
        func passes(_ line: String) async -> Bool {
            let code = exercise.solution.replacingOccurrences(of: "set -euo pipefail", with: line)
            let outcome = await runner.test(exercise, code: code, data: courses[exercise.language]!.dataFiles)
            guard case .ran(let results, _) = outcome else { return false }
            return results.allSatisfy(\.passed)
        }
        for line in ["set -eu\nset -o pipefail", "set -e -u -o pipefail", "set -ueo pipefail", "set -e; set -u; set -o pipefail",
                     "set -o errexit -o nounset -o pipefail", "set -Eeuo pipefail"] {
            #expect(await passes(line), "\(exercise.tag) recusou \(line)")
        }
        for line in ["set -eu", "set -uo pipefail", "set -eo pipefail", "set -o pipefail", "# set -euo pipefail"] {
            #expect(await !passes(line), "\(exercise.tag) aceitou \(line)")
        }
    }
}

/// A resposta certa de cada previsão é o que o bash faz de verdade com o script, na pasta que o
/// app monta: só com os arquivos que o exercício declara.
@Test(arguments: predictions)
func predictionMatchesBash(_ exercise: Exercise) async throws {
    let expect = try #require(exercise.prediction?.expect)
    let outcome = await ShellRunner(language: exercise.language)
        .run(exercise.starter, fileName: exercise.fileName, files: courses[exercise.language]!.dataFiles.filter { exercise.data.contains($0.key) })
    let process = try #require(outcome.process, "\(exercise.tag) não rodou: \(outcome.errors.map(\.message))")
    #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
    #expect(process.status == (expect.status ?? 0), "\(exercise.tag) terminou com \(process.status)")
    if let text = expect.stderr {
        #expect(process.stderr.contains(text), "\(exercise.tag): saída de erro \(process.stderr)")
    } else {
        #expect(process.stderr.isEmpty, "\(exercise.tag): saída de erro \(process.stderr)")
    }
}

/// A resposta certa muda de lugar: toda posição é a certa em alguma pergunta, e nenhuma em mais
/// de um terço delas. Quem chuta sempre a mesma opção não vai longe.
@Test(arguments: AppLanguage.allCases)
func answerPositionsVary(_ language: AppLanguage) {
    let questions = courses[language]!.exercises.compactMap(\.prediction)
    let positions = questions.compactMap { question in question.options.firstIndex { $0.id == question.answer } }
    #expect(positions.count == questions.count)
    for slot in 0..<(questions.map(\.options.count).min() ?? 0) {
        let count = positions.filter { $0 == slot }.count
        #expect(count > 0, "\(language.rawValue): a opção \(slot + 1) nunca é a certa")
        #expect(count * 3 <= positions.count, "\(language.rawValue): a opção \(slot + 1) é a certa em \(count) de \(positions.count)")
    }
}

/// Todo exemplo dos capítulos faz o que o texto promete: termina com 0 e sem nada na saída de
/// erro, a menos que seja `falha` (termina com outro código), `erro:` (a saída de erro tem o
/// trecho) ou `rastro:` (o trecho está no rastro do `set -x`, e só há rastro). Quando há pipeline, a última etapa dá a mesma saída que o exemplo inteiro.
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
                if let trace = CodeExample.tags(example.info).first(where: { $0.hasPrefix("rastro:") })?.dropFirst(7) {
                    #expect(process.stderr.contains(trace), "\(name): esperava \(trace), veio \(process.stderr)")
                    #expect(process.stderr.split(separator: "\n").allSatisfy { $0.hasPrefix("+") }, "\(name): \(process.stderr)")
                    #expect(example.expectedError == nil, "\(name): o rastro não é um erro")
                } else if let text = example.expectedError {
                    #expect(process.stderr.contains(text), "\(name): esperava \(text), veio \(process.stderr)")
                } else if !example.fails {
                    #expect(process.stderr.isEmpty, "\(name): saída de erro \(process.stderr)")
                }
                if let trace = example.pipeline {
                    let stages = await runner.stages(trace, files: files)
                    // O que o começo do bloco imprime não entra nas etapas, e por isso é o fim da saída.
                    let last = stages.last?.process?.stdout ?? ""
                    #expect(process.stdout.hasSuffix(last) && last.isEmpty == process.stdout.isEmpty, "\(name): a última etapa não bate com o exemplo")
                }
                ran += 1
            }
        }
        #expect(ran > 0)
    }
}
