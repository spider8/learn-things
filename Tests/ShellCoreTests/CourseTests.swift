import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

/// The course in both languages. Every test that looks at the content runs on both.
let courses: [AppLanguage: Course] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! ShellLanguage().loadCourse($0))
})
let course = courses[.pt]!

/// The fields from before the common model, to keep the tests readable.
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
/// The exercises with a script to write and tests to pass; the prediction ones are left out.
let graded = allExercises.filter { $0.kind != .predict }
let predictions = allExercises.filter { $0.kind == .predict }

extension Exercise: CustomTestStringConvertible {
    /// `en/ola`: the same id exists in both languages.
    var tag: String { language.rawValue + "/" + id }
    public var testDescription: String { tag }
}

@Suite struct CourseLoading {
    /// A rule's reason appears on its own in the test results: it is a complete sentence.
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
    /// The reference solution passes every test, through the same path the app uses. In a test that
    /// ends with 0 without expecting anything on standard error, it writes nothing there: the
    /// grader only looks for a snippet, and a `08: value too great for base` would pass silently.
    @Test(arguments: graded)
    func solutionPasses(_ exercise: Exercise) async {
        let runner = ShellRunner(language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.solution, data: courses[exercise.language]!.dataFiles)
        guard case .ran(let results, _) = outcome else {
            Issue.record("\(exercise.tag): the solution did not run: \(outcome)")
            return
        }
        for result in results where !result.passed {
            Issue.record("\(exercise.tag) · \(result.test.name): \(result.outcome) \(result.mismatches) \(result.process?.stderr ?? "")")
        }
        for result in results where result.test.stderr == nil && result.test.status.accepts(0) {
            #expect(result.process?.stderr.isEmpty ?? true, "\(exercise.tag) · \(result.test.name): error output \(result.process?.stderr ?? "")")
        }
    }

    /// The starting script doesn't pass everything: the exercise has something to do. A refactoring
    /// one starts out passing, but with what it forbids.
    @Test(arguments: graded)
    func starterFails(_ exercise: Exercise) async {
        let runner = ShellRunner(language: exercise.language)
        let outcome = await runner.test(exercise, code: exercise.starter, data: courses[exercise.language]!.dataFiles)
        switch outcome {
        case .compileFailed(let errors):
            #expect(exercise.kind == .fix, "\(exercise.tag): only a Fix it starts with a syntax error")
            #expect(errors.first.flatMap { ShellLanguage().glossary(for: $0, in: exercise.language) } != nil,
                    "\(exercise.tag): sem explicação para \(errors.first?.message ?? "")")
        case .ran(let results, _):
            #expect(results.contains { !$0.passed }, "\(exercise.tag): the starting script already passes everything")
            #expect(exercise.kind != .refactor, "\(exercise.tag): the starting script does not use what is forbidden")
        case .rejected:
            #expect(exercise.kind == .refactor, "\(exercise.tag): only a refactoring exercise starts with a forbidden word")
            let passes = await runner.test(exercise, code: exercise.starter, data: courses[exercise.language]!.dataFiles,
                                           enforcing: false)
            if case .ran(let results, _) = passes {
                #expect(results.allSatisfy { $0.passed }, "\(exercise.tag): the script to refactor should already work")
            } else {
                Issue.record("\(exercise.tag): the script to refactor did not run: \(passes)")
            }
        case .failed(let message):
            Issue.record("\(exercise.tag): \(message)")
        }
        #expect(ShellLanguage().violations(of: exercise, in: exercise.solution).isEmpty, "\(exercise.tag): the solution uses what is forbidden")
    }

    /// Wrong but plausible answers, in `WrongAnswers/<idioma>/<exercício>/`, can't pass. Both
    /// languages have the same ones, with the same file names.
    @Test(arguments: AppLanguage.allCases)
    func wrongAnswersAreRejected(_ language: AppLanguage) async throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers")
        let runner = ShellRunner(language: language)
        let dir = folder.appendingPathComponent(language.rawValue)
        let other = folder.appendingPathComponent(language == .pt ? "en" : "pt")
        var checked = 0
        for id in try FileManager.default.contentsOfDirectory(atPath: dir.path) where !id.hasPrefix(".") {
            let exercise = try #require(courses[language]!.exercise(id: id), "WrongAnswers/\(language.rawValue)/\(id) has no exercise")
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent(id).path).filter { $0.hasSuffix(".sh") }
            let mirror = (try? FileManager.default.contentsOfDirectory(atPath: other.appendingPathComponent(id).path)) ?? []
            #expect(Set(files) == Set(mirror.filter { $0.hasSuffix(".sh") }), "\(id): the wrong answers of the two languages do not match")
            for file in files {
                let code = try String(contentsOf: dir.appendingPathComponent(id).appendingPathComponent(file), encoding: .utf8)
                let outcome = await runner.test(exercise, code: code, data: courses[language]!.dataFiles)
                switch outcome {
                case .ran(let results, _):
                    #expect(results.contains { !$0.passed }, "\(language.rawValue)/\(id)/\(file) passed every test")
                case .compileFailed(let errors):
                    Issue.record("\(language.rawValue)/\(id)/\(file) has a syntax error, so it tests nothing: \(errors.map(\.message))")
                case .rejected, .failed:
                    break
                }
                checked += 1
            }
        }
        #expect(checked > 0)
    }

    /// Right answers that aren't the reference one: the count aligned some other way, or not aligned.
    @Test(arguments: AppLanguage.allCases, [
        ("paginas-mais-pedidas", #"awk '{ n[$7]++ } END { for (p in n) print n[p], p }' access.log | sort -k1,1nr -k2,2 | head -n "$1""#),
        ("contar-por-extensao", #"find "$1" -type f -name '*.*' | sed 's/.*\.//' | tr A-Z a-z | sort | uniq -c | sort -k1,1nr -k2,2 | sed 's/^ *//'"#),
        ("grava-sem-estragar", "[ -f \"$1\" ] || exit 1\nt=$(mktemp \"$1.XXXXXX\") && sort \"$1\" > \"$t\" && mv \"$t\" \"$1\""),
        ("grava-sem-estragar", "if [ ! -f \"$1\" ]; then echo oi >&2; exit 3; fi\nt=$(mktemp \"$1.XXXXXX\")\nsort \"$1\" > \"$t\"\nmv \"$t\" \"$1\""),
        ("regiao-por-argumento", "set -o pipefail\ngrep -h \"^[^,]*,$1,\" *.csv | cut -d, -f3,4 | tr , ' '"),
        // Loops that filter end with the code of the last line read.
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
            Issue.record("\(exercise.tag) did not run")
            return
        }
        for result in results { #expect(result.passed, "\(exercise.tag) · \(result.test.name): \(result.mismatches)") }
    }

    /// In the lock, the `mkdir` code decides, however it is written; checking the folder beforehand
    /// doesn't count.
    @Test(arguments: AppLanguage.allCases)
    func theLockIsDecidedByMkdir(_ language: AppLanguage) async throws {
        let exercise = try #require(courses[language]?.exercise(id: "trava"))
        let busy = language.t("already running", "já está rodando")
        func passes(_ take: String) async -> Bool {
            let code = take.replacingOccurrences(of: "LOCK", with: "lock").replacingOccurrences(of: "BUSY", with: "{ echo '\(busy)' >&2; exit 1; }")
                + "\n\"$@\"\ncode=$?\nrmdir lock\nexit $code"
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

    /// The `set -euo pipefail` the statement says to keep is valid written any way, as long as the
    /// three options stay on.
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

/// The right answer of each prediction is what bash really does with the script, in the folder the
/// app sets up: only with the files the exercise declares.
@Test(arguments: predictions)
func predictionMatchesBash(_ exercise: Exercise) async throws {
    let expect = try #require(exercise.prediction?.expect)
    let outcome = await ShellRunner(language: exercise.language)
        .run(exercise.starter, fileName: exercise.fileName, files: courses[exercise.language]!.dataFiles.filter { exercise.data.contains($0.key) })
    let process = try #require(outcome.process, "\(exercise.tag) did not run: \(outcome.errors.map(\.message))")
    #expect(process.stdout == expect.output, "\(exercise.tag) imprimiu \(process.stdout.debugDescription)")
    #expect(process.status == (expect.status ?? 0), "\(exercise.tag) ended with \(process.status)")
    if let text = expect.stderr {
        #expect(process.stderr.contains(text), "\(exercise.tag): error output \(process.stderr)")
    } else {
        #expect(process.stderr.isEmpty, "\(exercise.tag): error output \(process.stderr)")
    }
}

/// The right answer moves around: every position is the right one in some question, and none in
/// more than a third of them. Someone who always guesses the same option won't get far.
@Test(arguments: AppLanguage.allCases)
func answerPositionsVary(_ language: AppLanguage) {
    let questions = courses[language]!.exercises.compactMap(\.prediction)
    let positions = questions.compactMap { question in question.options.firstIndex { $0.id == question.answer } }
    #expect(positions.count == questions.count)
    for slot in 0..<(questions.map(\.options.count).min() ?? 0) {
        let count = positions.filter { $0 == slot }.count
        #expect(count > 0, "\(language.rawValue): option \(slot + 1) is never the right one")
        #expect(count * 3 <= positions.count, "\(language.rawValue): option \(slot + 1) is the right one in \(count) of \(positions.count)")
    }
}

/// Every chapter example does what the text promises: it ends with 0 and nothing on standard error,
/// unless it is `falha` (ends with another code), `erro:` (standard error has the snippet) or
/// `rastro:` (the snippet is in the `set -x` trace, and there is only a trace). When there is a
/// pipeline, the last stage gives the same output as the whole example.
@Suite struct ChapterExamples {
    @Test(arguments: AppLanguage.allCases)
    func everyExampleBehaves(_ language: AppLanguage) async {
        let runner = ShellRunner(language: language)
        let files = courses[language]!.dataFiles
        var ran = 0
        for chapter in courses[language]!.chapters {
            for (index, example) in ShellLanguage().examples(in: chapter.text).enumerated() where example.runnable {
                let name = "\(language.rawValue)/\(chapter.id), exemplo \(index + 1)"
                let outcome = await runner.run(example.source, fileName: ShellLanguage().exampleFile, files: files)
                guard let process = outcome.process else {
                    Issue.record("\(name) did not run: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
                    continue
                }
                #expect(!process.timedOut, "\(name) ran out of time")
                if example.fails {
                    #expect(process.status != 0, "\(name) devia falhar")
                } else {
                    #expect(process.status == 0, "\(name) ended with \(process.status): \(process.stderr)")
                }
                if let trace = CodeExample.tags(example.info).first(where: { $0.hasPrefix("rastro:") })?.dropFirst(7) {
                    #expect(process.stderr.contains(trace), "\(name): esperava \(trace), veio \(process.stderr)")
                    #expect(process.stderr.split(separator: "\n").allSatisfy { $0.hasPrefix("+") }, "\(name): \(process.stderr)")
                    #expect(example.expectedError == nil, "\(name): the trace is not an error")
                } else if let text = example.expectedError {
                    #expect(process.stderr.contains(text), "\(name): esperava \(text), veio \(process.stderr)")
                } else if !example.fails {
                    #expect(process.stderr.isEmpty, "\(name): error output \(process.stderr)")
                }
                if let trace = example.pipeline {
                    let stages = await runner.stages(trace, files: files)
                    // What the start of the block prints doesn't go into the stages, and so it is
                    // the end of the output.
                    let last = stages.last?.process?.stdout ?? ""
                    #expect(process.stdout.hasSuffix(last) && last.isEmpty == process.stdout.isEmpty, "\(name): the last stage does not match the example")
                }
                ran += 1
            }
        }
        #expect(ran > 0)
    }
}
