import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

@Suite struct Scripts {
    let runner = ShellRunner(language: .pt)

    @Test func syntaxErrorStopsBeforeRunning() async {
        let outcome = await runner.run("echo antes\nif true\n  echo x\nfi\n")
        #expect(!outcome.ran)
        #expect(outcome.errors.first?.line == 4)
        #expect(outcome.errors.first?.message.contains("unexpected token") == true)
        #expect(outcome.errors.count == 1, "bash's second line, which repeats the code, goes away")
    }

    @Test func runtimeErrorsPointAtTheLine() async {
        let outcome = await runner.run("echo um\nnao_existe\necho dois\n")
        #expect(outcome.process?.stdout == "um\ndois\n")
        #expect(outcome.errors.map(\.line) == [2])
        #expect(outcome.errors.first.flatMap { ShellLanguage().glossary(for: $0, in: .pt) }?.id == "nao-encontrado")
    }

    /// The `\r` of a Windows line ending doesn't show in the bash message: without the `^M`, it
    /// makes no sense.
    @Test func windowsLineEndingsAreNamed() async {
        for script in ["#!/bin/bash\r\nif true; then\r\necho a\r\nfi\r\n", "echo a\r\ncd dados\r\n"] {
            let outcome = await runner.run(script)
            let error = outcome.errors.first
            #expect(error?.rendered.hasSuffix("^M") == true)
            #expect(error.flatMap { ShellLanguage().glossary(for: $0, in: .pt) }?.id == "crlf")
        }
    }

    /// A file the script deleted and one it never created are missing for different reasons.
    @Test func missingAndLeftoverFilesSayWhereTheyCameFrom() async {
        let files = ["a.txt": "a\n", "tmp/b.txt": "b\n"]
        func mismatches(_ code: String, after: [String: String] = [:], absent: [String] = []) async -> [Mismatch] {
            let program = ProgramTest(files: files, stdout: "", filesAfter: after, absent: absent)
            return await ShellRunner.runTest(TestCase(title: "t", program: program), index: 0, code: code, fileName: "x.sh", files: [:], language: .pt).mismatches
        }
        #expect(await mismatches("rm a.txt", after: ["a.txt": "a\n"]) == [.missing(name: "a.txt", expected: "a\n", existed: true)])
        #expect(await mismatches("true", after: ["c.txt": "c\n"]) == [.missing(name: "c.txt", expected: "c\n", existed: false)])
        #expect(await mismatches("true", absent: ["tmp"]) == [.leftover(name: "tmp", existed: true)])
        #expect(await mismatches("echo > c.txt", absent: ["c.txt"]) == [.leftover(name: "c.txt", existed: false)])
        #expect(await mismatches("rm -r tmp", after: ["a.txt": "a\n"], absent: ["tmp"]).isEmpty)
    }

    /// A bash error in the middle of the script fails the test that doesn't expect it, even with
    /// the right output.
    @Test func aBashErrorFailsATestThatPrintedTheRightThing() async {
        func result(_ code: String, _ program: ProgramTest) async -> TestResult {
            await ShellRunner.runTest(TestCase(title: "t", program: program), index: 0, code: code, fileName: "x.sh", files: [:], language: .pt)
        }
        let octal = "if (( $1 >= 70 )); then echo sim; else echo nao; fi"
        let failed = await result(octal, ProgramTest(args: ["08"], stdout: "nao\n"))
        #expect(!failed.passed)
        #expect(failed.failure == nil, "the error is the script's, not the app's")
        #expect(failed.message != nil)
        #expect(failed.diagnostics.map(\.line) == [1])
        #expect(await result(octal, ProgramTest(args: ["8"], stdout: "nao\n")).passed)
        #expect(await result("nada; exit 3", ProgramTest(stdout: "", status: 3)).passed)
        #expect(await result("nada; exit 3", ProgramTest(stdout: "", status: .nonzero)).passed)
        #expect(await !result("true", ProgramTest(stdout: "", status: .nonzero)).passed)
        #expect(await result("grep x /dev/null", ProgramTest(stdout: "", status: .any)).passed)
        #expect(await !result("nada", ProgramTest(stdout: "", status: .any)).passed)
        #expect(await result("nada; true", ProgramTest(stdout: "", stderr: "not found")).passed)
        #expect(await result("echo aviso >&2", ProgramTest(stdout: "")).passed, "only what bash reports counts")
    }

    @Test func indentIsIgnoredOnlyWhenAsked() {
        #expect(ShellRunner.sameOutput("   6 /a b\n   4 /c\n", "6 /a b\n      4 /c", ignoringIndent: true))
        #expect(!ShellRunner.sameOutput("   6 /a\n", "6 /a\n"))
        #expect(!ShellRunner.sameOutput("   6 /a\n", "   6  /a\n", ignoringIndent: true))
        #expect(!ShellRunner.sameOutput("   6 /a\n   4 /b\n", "6 /a\n\n4 /b\n", ignoringIndent: true))
    }

    @Test func filesAndArgumentsReachTheScript() async {
        let outcome = await runner.run("wc -l < \"$1\" | tr -d ' '", arguments: ["dados/a b.txt"],
                                       files: ["dados/a b.txt": "1\n2\n3\n"])
        #expect(outcome.process?.stdout == "3\n")
    }

    @Test func homeIsTheRunFolder() async {
        let outcome = await runner.run("cd ~ && [ \"$PWD\" = \"$HOME\" ] && ls")
        #expect(outcome.process?.stdout == "script.sh\n")
    }

    @Test func pipelineStages() async throws {
        let trace = try #require(PipelineTrace.find(in: "x=3\nprintf 'b\\na\\nb\\n' |\n  sort |\n  uniq -c | head -$x\n"))
        #expect(trace.stages == ["printf 'b\\na\\nb\\n'", "sort", "uniq -c", "head -$x"])
        let stages = await runner.stages(trace)
        #expect(stages.map { $0.process?.stdout ?? "" } == ["b\na\nb\n", "a\nb\nb\n", "   1 a\n   2 b\n", "   1 a\n   2 b\n"])
    }

    @Test func stagesLeaveOutWhatCameBefore() async throws {
        let trace = try #require(PipelineTrace.find(in: "x=2\nprintf 'z\\n' | sort\nprintf 'b\\na\\nc\\n' | sort | head -$x\n"))
        let stages = await runner.stages(trace)
        #expect(stages.map { $0.process?.stdout } == ["b\na\nc\n", "a\nb\nc\n", "a\nb\n"])

        let chained = try #require(PipelineTrace.find(in: "false &&\nprintf 'a\\n' | sort\n"))
        #expect(await runner.stages(chained).first?.process?.stdout == "")
    }

    /// A multiline stage (the text of sed's `a\` on the line below, an awk in blocks) runs as
    /// written; only what is displayed goes on one line. And the `\` that leads to the `|`
    /// disappears.
    @Test func multilineStagesRunAsWritten() async throws {
        let code = "printf 'a\\nb\\n' \\\n  | sed '/a/a\\\nx\n' | awk '\n{ n++ }\nEND { print n }'\n"
        let trace = try #require(PipelineTrace.find(in: code))
        #expect(trace.stages.count == 3)
        let stages = await runner.stages(trace)
        #expect(stages.map { $0.process?.stdout ?? "" } == ["a\nb\n", "a\nx\nb\n", "3\n"])
    }
}

/// A script that prints without stopping is ended by the output cap, well before the deadline, and
/// the result says so instead of comparing the flood with the expected output.
@Suite struct EndlessOutput {
    static let loops = ["while true; do echo oi; done", "while true; do printf x; done",
                        "while true; do echo oi >&2; done", "while true; do echo oi; done | cat"]

    @Test(.timeLimit(.minutes(1)), arguments: loops, AppLanguage.allCases)
    func testsSayItPrintedTooMuch(_ loop: String, _ language: AppLanguage) async throws {
        let course = courses[language]!
        let exercise = try #require(course.exercise(id: "ola"))
        guard case .ran(let results, _) = await ShellRunner(language: language).test(exercise, code: loop, course: course) else {
            Issue.record("did not run")
            return
        }
        for result in results {
            #expect(result.outcome == .printedTooMuch)
            #expect(result.mismatches.isEmpty)
            let process = try #require(result.process)
            #expect(process.duration < ShellRunner.testTimeLimit)
            #expect(process.stdout.utf8.count + process.stderr.utf8.count == 64 * 1024)
        }
    }

    @Test(.timeLimit(.minutes(1)), arguments: loops) func scriptsAreCut(_ loop: String) async throws {
        let process = try #require(await ShellRunner(language: .pt).run(loop).process)
        #expect(process.truncated)
        #expect(!process.succeeded)
        #expect(process.duration < ShellRunner.runTimeLimit)
        #expect(process.stdout.utf8.count + process.stderr.utf8.count == 128 * 1024)
    }

    @Test(.timeLimit(.minutes(1))) func stagesAreCut() async throws {
        let trace = try #require(PipelineTrace.find(in: "yes oi | head -n 2\n"))
        let stages = await ShellRunner(language: .pt).stages(trace)
        #expect(stages.first?.process?.truncated == true)
        #expect(stages.last?.process?.truncated == false)
        #expect(stages.last?.process?.stdout == "oi\noi\n")
    }

    /// A lot of output that fits under the cap is kept whole.
    @Test func longOutputIsKept() async throws {
        let process = try #require(await ShellRunner(language: .pt).run("seq 1 20000").process)
        #expect(process.succeeded)
        #expect(process.stdout == (1...20000).map { "\($0)\n" }.joined())
    }

    /// A command that fails on every iteration appears once, not thousands of times.
    @Test(.timeLimit(.minutes(1))) func repeatedComplaintsCountOnce() async {
        let outcome = await ShellRunner(language: .pt).run("echo um\nwhile true; do nao_existe; done\n")
        #expect(outcome.process?.truncated == true || outcome.process?.timedOut == true)
        #expect(outcome.errors.map(\.line) == [2])
    }
}

@Suite struct Pipelines {
    @Test func onlyTheLastTopLevelCommandCounts() {
        #expect(PipelineTrace.find(in: "echo a | wc -l\necho fim") == nil)
        #expect(PipelineTrace.find(in: "grep x f | sort || echo nada") == nil)
        #expect(PipelineTrace.find(in: "for f in a b; do echo $f; done | sort -r")?.stages == ["for f in a b; do echo $f; done", "sort -r"])
        #expect(PipelineTrace.find(in: "echo 'a|b' | cut -d'|' -f2 # o segundo")?.stages == ["echo 'a|b'", "cut -d'|' -f2 # o segundo"])
        #expect(PipelineTrace.find(in: "x=$(echo a | tr a b)\necho \"$x\" | rev")?.preamble == "x=$(echo a | tr a b)")
        #expect(PipelineTrace.find(in: "cat <<FIM | sort\nb\na\nFIM\n") == nil)
        #expect(PipelineTrace.find(in: "if true; then echo a | sort; fi") == nil)
    }
}

@Suite struct Highlighting {
    func kinds(_ code: String) -> [String: HighlightKind] {
        let ns = code as NSString
        var out: [String: HighlightKind] = [:]
        for span in Highlighter.shell(code) { out[ns.substring(with: span.range)] = span.kind }
        return out
    }

    @Test func commandsKeywordsAndVariables() {
        let k = kinds("for f in *.txt; do\n  grep -c \"$f\" \"${f%.txt}\" # conta\ndone")
        #expect(k["for"] == .keyword)
        #expect(k["in"] == .keyword)
        #expect(k["grep"] == .command)
        #expect(k["-c"] == .option)
        #expect(k["$f"] == .variable)
        #expect(k["${f%.txt}"] == .variable)
        #expect(k["# conta"] == .comment)
        #expect(k["done"] == .keyword)
    }

    /// The editor highlights on every keystroke: the text stops anywhere, even right after a `\\`.
    @Test func halfTypedTextStaysInsideTheText() {
        let script = #"cat a\ b <<FIM | sed "s/\$x/$(( n + 1 ))/" $'a\n' ${v%\}} `ls`; x=(a\)"# + "\nFIM\n"
        for count in 0...script.utf16.count {
            let typed = String(decoding: script.utf16.prefix(count), as: UTF16.self)
            #expect(Highlighter.shell(typed).allSatisfy { $0.range.upperBound <= count }, "\(typed)")
        }
    }

    @Test func heredocBodyIsText() {
        let k = kinds("cat <<FIM\nif then $x\nFIM\necho ok")
        #expect(k["if then $x\n"] == .string)
        #expect(k["echo"] == .builtin)
    }

    @Test func assignmentsAndSubstitutions() {
        let k = kinds("total=$(wc -l < f)\necho $((total + 1))")
        #expect(k["total"] == .variable)
        #expect(k["wc"] == .command)
        #expect(k["1"] == .number)
    }
}

@Suite struct Diagnostics {
    @Test func shellcheckOutput() {
        let found = Diagnostic.parseShellCheck("conta.sh:3:6: note: Double quote to prevent globbing and word splitting. [SC2086]\n",
                                               file: "conta.sh", source: "a\nb\necho $x\n")
        #expect(found.first?.line == 3)
        #expect(found.first?.code == "SC2086")
        #expect(found.first?.rendered == "3 │ echo $x\n  │      ^")
    }

    @Test func glossaryPrefersBash4BeforeCommandNotFound() {
        #expect(ErrorGlossary.match("mapfile: command not found", in: .en)?.id == "bash4")
        #expect(ErrorGlossary.match("ls: command not found", in: .en)?.id == "nao-encontrado")
        #expect(ErrorGlossary.match("$'\\r': command not found", in: .pt)?.id == "crlf")
    }

    /// The messages come from the real bash, so that each explanation's snippet is what it writes.
    @Test(arguments: [("set -u\na=()\necho \"${a[@]}\"", "array-vazio"), ("set -u\na=()\necho \"${a[*]}\"", "array-vazio"),
                      ("set -u\necho \"$x\"", "nao-definida"), ("x=18.90\necho $((x * 2))", "so-inteiros"),
                      ("echo $((1 +))", "operando"), ("f() {\n  for i in 1; do\n    echo $i\n}", "token-inesperado")])
    func bashMessagesFindTheirExplanation(_ script: String, _ id: String) async {
        let error = await ShellRunner(language: .pt).run(script).errors.first
        #expect(error.flatMap { ShellLanguage().glossary(for: $0, in: .pt) }?.id == id, "\(error?.message ?? "sem erro")")
    }

    @Test func glossaryHasTheSameIdsInBothLanguages() {
        #expect(ErrorGlossary.all(in: .en).map(\.id) == ErrorGlossary.all(in: .pt).map(\.id))
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.patterns.map(\.key))
    }
}
