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
        #expect(outcome.errors.count == 1, "a segunda linha do bash, que repete o código, sai")
    }

    @Test func runtimeErrorsPointAtTheLine() async {
        let outcome = await runner.run("echo um\nnao_existe\necho dois\n")
        #expect(outcome.process?.stdout == "um\ndois\n")
        #expect(outcome.errors.map(\.line) == [2])
        #expect(outcome.errors.first.flatMap { ShellLanguage().glossary(for: $0, in: .pt) }?.id == "nao-encontrado")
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

    /// Uma etapa de várias linhas (o texto do `a\` do sed na linha de baixo, um awk em blocos)
    /// roda como foi escrita; só o que aparece fica numa linha. E o `\` que leva ao `|` some.
    @Test func multilineStagesRunAsWritten() async throws {
        let code = "printf 'a\\nb\\n' \\\n  | sed '/a/a\\\nx\n' | awk '\n{ n++ }\nEND { print n }'\n"
        let trace = try #require(PipelineTrace.find(in: code))
        #expect(trace.stages.count == 3)
        let stages = await runner.stages(trace)
        #expect(stages.map { $0.process?.stdout ?? "" } == ["a\nb\n", "a\nx\nb\n", "3\n"])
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

    @Test func glossaryHasTheSameIdsInBothLanguages() {
        #expect(ErrorGlossary.all(in: .en).map(\.id) == ErrorGlossary.all(in: .pt).map(\.id))
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.patterns.map(\.key))
    }
}
